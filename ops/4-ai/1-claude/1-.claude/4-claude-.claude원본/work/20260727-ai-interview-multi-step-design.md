# 採用フロー「AI 面接ステップの複数化」設計（2026-07-27）

対象 issue: [#2038](https://github.com/jsontyper/wing/issues/2038)（親 [#1648](https://github.com/jsontyper/wing/issues/1648)）
関連: [#2027](https://github.com/jsontyper/wing/issues/2027)（ステップ同一性。本 issue はここから切り出された）/
[#2039](https://github.com/jsontyper/wing/issues/2039)（動画説明会ステップの複数化）/
[#2028](https://github.com/jsontyper/wing/issues/2028)（応募者が 2 つ目のステップに到達できない）

先行設計: `.claude/work/20260725-recruitment-flow-step-identity-design.md`（以下「#2027 設計書」）。
本書は §8-1 を出発点に、AI 面接固有の事情を調査して具体化したものである。

**本書は設計方針であり、コードは 1 行も変更していない。** 実装着手前に §10 の未決事項の合意が要る。

解くべき問題を 1 行で言うと:

> **AI 面接ステップの「中身」は `JobInterviewConfig` にあり、スキーマ制約（`jobId @member-10`）で
> 1 募集 1 件に固定されている。** さらに 1 ステップが 3 行の `job_route_urls` で構成され、
> その 3 行すべてが種別からしか決まらない固定 URL なので、応募者側も 2 つ目に到達できない。

リポジトリ表記:

- `company-web` = `wing/services/company-web`（企業管理画面）— 本書のパスは特記なき限りこのリポジトリの相対パス
- `wing-frontend` = 応募者向けサービス。**Prisma schema の真実源**（`.claude/skills/schema-sync`）
- `ai-backend` = `wing-ai-backend`（AI 面接ランタイム。Python / FastAPI / SQLAlchemy）

---

## 0. 要旨（先に結論）

| # | 論点 | 結論 |
|---|---|---|
| 1 | 3 行構成の扱い | **3 行すべてに識別子が要る**（先頭行だけでは足りない）。理由は §2。ただし識別子は #2027 の行単位 `stepAccessUid` をそのまま使い、**ステップの同一性は「先頭行 = `flowStepType` を持つ行」で定義する**ので、新しい識別子は要らない |
| 2 | `@member-10` 撤廃の影響 | company-web で **8 箇所がコンパイルエラー**、**2 箇所が silent な論理バグ**、wing-frontend で **seed 2 箇所がコンパイルエラー**。加えて **ai-backend（第 3 のリポジトリ）** の SQLAlchemy モデル 3 箇所。詳細は §4 |
| 3 | 第 3 のリポジトリ | **`wing-ai-backend` が `job_interview_configs` を直接読んでいる**（`app/services/interview_config_resolver.py:88-95`, `:157-165`）。issue にも #2027 設計書にも記載が無い。**config を行単位化しても ai-backend を直さなければ実行時は依然として 1 件目が使われる** |
| 4 | 既存データ移行 | **移行対象は 0 件。** `aiInterview × 2` の 3 募集は**すべて論理削除済みの E2E 生成物**で、`JobInterviewConfig` を 1 件も持たない（§6） |
| 5 | 短期の緩和策 | 「AI 面接ステップは 1 募集 1 つまで」を UI で強制する。**既存 3 件は削除済みなので「既存データの扱い」の仕様判断は不要**（§7） |
| 6 | #2027 との依存 | **短期緩和策は完全独立で即着手できる。** 恒久対応のうち URL 部分は #2027 の **PR 1・PR 3** の後、config 部分は #2027 の **PR 7** の後（§8） |
| 7 | middleware の隠れた地雷 | `mobileRedirect` の `EXCLUDED_PATHS`（`wing-frontend/src/middleware/mobile-redirect.ts:6-17`）が**完全一致**で照合しており、uid を足すと**モバイル応募者が氏名入力画面に入れなくなる**（§2.4.1）。issue にも #2027 設計書にも記載が無い |
| 8 | 再受験導線 | `/interview-setup/camera-check` へのハードコード遷移が **52 箇所 / 29 ファイル**（§2.5）。壊れはしないが Route Plan の管理外であることを設計として明示する必要がある |

---

## 1. 現状の整理

### 1.1 同一性の連鎖と、切れている箇所

```
[企業側] AI面接ステップ UI（右カラム）
    AiInterviewContent は stepTitle と header しか受け取らない
        src/components/features/agenda/recruitment-flow/recruitment-flow-content.tsx:37-38
          ↓  ①切れている: どのステップかが渡らない
[企業側] 中身の取得
    useInterviewConfig({ companyCode, jobCode }) — 募集単位
        .../ai-interview-content/hooks/use-interview-config.hook.ts:94, :99
          ↓
[企業側] 保存先
    JobInterviewConfig を jobId @member-10 で 1 募集 1 件に固定
        wing-frontend/prisma/schema.prisma:767（jobId）/ :768（jobCode）
          ↓  ②切れている: スキーマ上そもそも 2 件持てない
[DB]    job_route_urls 3 行（= AI面接ステップ 1 つ）
    3 行とも種別からしか決まらない固定 URL
        src/components/contents/recruitment-flow/hooks/use-recruitment-flow-step.hook.ts:169-170
          ↓  ③切れている: 同種ステップは必ず同じ 3 URL
[応募者] Route Plan の現在位置特定
    routes.findIndex(url 一致) = 先頭一致
        wing-frontend/src/libs/route-plan-url-sync.ts:41
          ↓  ④切れている: 2 つ目に到達できず巻き戻る（#2028）
[ai-backend] 面接中の設定解決
    job_id だけで JobInterviewConfig を .first() で 1 件引く
        wing-ai-backend/app/services/interview_config_resolver.py:157-165
          ↓  ⑤切れている: ステップという概念が存在しない
```

**⑤は #2027 設計書にも issue にも書かれていない。** ②を直しても⑤が残ると、企業側で 2 つのアジェンダを
作り分けられても、実際の面接では常に同じ 1 件が使われる。

### 1.2 `JobInterviewConfig` / `JobInterviewSection` のスコープ

`wing-frontend/prisma/schema.prisma`（`origin/main` と `release/20260804` で行番号一致を確認）:

| 箇所 | 内容 |
|---|---|
| `:765-782` | `model JobInterviewConfig` |
| `:767` | `jobId String @member-10 @member-12("job_id")` — **1 募集 1 件（論理削除行を含む）** |
| `:768` | `jobCode String @member-10 @member-12("job_code")` |
| `:779` | `job Job @member-13(fields: [jobId], references: [id])` |
| `:780` | `jobInterviewSections JobInterviewSection[]` |
| `:98` | `Job.interviewConfig JobInterviewConfig?` — **単数**（`jobId @member-10` に由来） |
| `:804-823` | `model JobInterviewSection` |
| `:806` | `jobInterviewConfigId BigInt` — config 単位。**config が分かれれば section も自然に分かれる** |

**`JobInterviewSection` 側は変更不要。** issue 本文は「`JobInterviewSection` の紐付け見直しが要る」と書いているが、
section は `jobInterviewConfigId` の FK でぶら下がるだけで `jobId` を持たない（`:804-823`）。
config が行単位になれば section も自動的に行単位になる。見直しが要るのは**インデックス**（`@@index` が
1 つも無い。ai-backend 側は `Index("ix_job_interview_sections_config_id", ...)` を宣言している
—`wing-ai-backend/app/models/job_interview_section.py:88`—が Prisma schema には無い）だけである。

補足: `@@unique` の効果として、**論理削除された config も 1 募集 1 件を占有する**。
`PUT /interview-config` は既存行があれば `deleted: false, deletedAt: null` で**復活させる**
（`src/app/api/companies/[companyCode]/jobs/[jobCode]/interview-config/route.ts:236-244`）。
つまり「削除 → 再作成」が「削除 → 復活」として実装されている。**この復活パターンは unique 撤廃後は成立しない**（§4.4）。

### 1.3 AI 面接ステップの「3 行構成」が意味するもの

`buildNewStepUrls`（`src/components/contents/recruitment-flow/hooks/use-recruitment-flow-step.hook.ts:167-181`）:

```
case FLOW_STEP_TYPE.AI_INTERVIEW:            // :169
  return ['/interview-setup/enter-name/', '/interview-setup/camera-check', `/v2/interview/custom/${companyCode}`];  // :170
```

新規募集の初期フローにも同じ 3 行が入る（`src/libs/job-route-urls.server.ts:311-364`。AI 面接の 3 行は `:323-353`）。
**アジェンダ有効の募集は作った瞬間から AI 面接ステップを 1 つ持っている。**
だから「ステップを追加」で AI 面接を選ぶと即座に 2 つ目になる。

行の役割:

| # | url | `flow_step_type` | `step_title` | 役割 |
|---|---|---|---|---|
| 1 | `/interview-setup/enter-name/` | `aiInterview` | `AI面接` | **ステップの代表行**。種別・タイトルはこの行だけが持つ |
| 2 | `/interview-setup/camera-check` | `NULL` | `NULL` | 通過画面 |
| 3 | `/v2/interview/custom/{companyCode}` | `NULL` | `NULL` | 面接画面への**ランチャー** |

「先頭行だけが `flowStepType` / `stepTitle` を持つ」は作成側の不変条件として実装されている
（`use-recruitment-flow-step.hook.ts:334-335` の `flowStepType: index === 0 ? type : null`）。
ローカル DB でも例外なし（§1.6）。

3 行目は**ページですらない**。`/v2/interview/custom/[company]/page.tsx:16-17` は
`uuidv4()` でセッション ID を採番して `/v2/interview/custom/{company}/{sessionId}` へ即リダイレクトする。
つまり応募者がこの URL に留まる時間はゼロで、リダイレクト後の pathname
（`/v2/interview/custom/jsontyper/<uuid>`）は Route Plan のどの route とも一致しない。

### 1.4 middleware / interview-setup-redirect との関係

#### matcher（`wing-frontend/src/middleware.ts:97-120`）

| 行 | パターン | AI 面接 3 行との関係 |
|---|---|---|
| `:103` | `/interview-setup/(.*)` | 1 行目・2 行目が対象 |
| `:113` | `/v2/interview/:path*` | 3 行目が対象 |

`composedMiddleware`（`:14-29`）の順序は `mobileInterviewRedirect`（`:25`）→ `authGuard`（`:26`）→
`interviewSetupRedirect`（`:28`）。**`mobileInterviewRedirect` も `/v2/interview/*` を触る**（issue 未記載）。

#### `interviewSetupRedirect`（`wing-frontend/src/middleware/interview-setup-redirect.ts`）

**この middleware は `/interview-setup/*` 全体では動かない。** 発火条件は `:44`:

```ts
if (!token || pathname !== process.env.NEXT_PUBLIC_ENTRY_URL) return;
```

`.env:22` の値は `NEXT_PUBLIC_ENTRY_URL="/interview-setup/enter-name"` で、`:35-38` の `normalizePathname` が
末尾スラッシュを落とすため、**AI 面接ステップの 1 行目（`/interview-setup/enter-name/`）とちょうど一致する**。
これが issue の言う「`interview-setup-redirect` の対象」の実体である。2 行目・3 行目は対象外。

発火後の処理:

| 行 | 内容 |
|---|---|
| `:58-63` | `/api/companies/{companyCode}/jobs/{jobCode}` を self-fetch |
| `:67` | `routeUrls` を `order` 昇順にして先頭を取る |
| `:74` | `isRoutePlanUrl = routeUrls.some((route) => getPathname(route.url) === pathname)` — **pathname 完全一致** |
| `:76-78` | route plan 上の URL かつ marker 付きなら通す |
| `:80` | それ以外は `/controller/entry` へリダイレクト |
| `:83-85` | `routeUrls` が無い募集は `job.interviewSetupUrl` へリダイレクト（**採用フローを使わない導線**） |

`:74` が参照する `routeUrls` は API 側で `getRouteUrlsExtension`
（`wing-frontend/src/libs/route-urls-extension.ts:60-108`。`/api/companies/[companyCode]/jobs/[jobCode]/route.ts:142`）
を通っており、**`{seminar_access_uid}` などのプレースホルダーは解決済み**。したがって
`{step_access_uid}` もサーバー解決さえされていれば `:74` の比較は成立する。

#### `/interview-setup/*` は採用フロー専用ではない

`wing-frontend/src/app/interview-setup/` 配下の実ページ（**氏名入力だけで 8 種類**）:

```
enter-name/                      enter-name-and-adviser/     enter-name-loginless/
enter-name-only/                 enter-name-only/mobile/     enter-name-school-name/
enter-name-with-applicant-id/    enter-name-with-birthday/   tutorial/enter-name/
camera-check/                    camera-check/mobile/        tutorial/camera-check/
browser-check/  config-check/  mic-check/  mic-check/mobile/  select-interviewer/
speaker-check/  speaker-check/mobile/  tutorial/*
```

どれを使うかは**募集単位の設定** `Job.interviewSetupUrl` で決まる
（許容値は `company-web/src/utils/interview-setup-url.ts:10-29` の 5 種＋非公開の 1 種 `:38`）。
`interviewSetupRedirect:83-85` がこの値で飛ばす。
**採用フロー（`routeUrls`）がある募集ではこの経路は使われない**（`:69-81` で return するため）が、
逆に言うと**採用フローを持たない募集が同じ静的ページを使い続けている**。
→ **動的セグメント化しても静的ページは残さなければならない**（§3.4）。

さらに、採用フローの AI 面接ステップは `Job.interviewSetupUrl` を**参照していない**
（`buildNewStepUrls:170` が `/interview-setup/enter-name/` を直書き）。
ローカル DB には `/interview-setup/enter-name-only/mobile` を先頭行に持つ AI 面接ステップが 40 件あり（§1.6）、
これは seed か手作業で行を書き換えたものである。**「フローの AI 面接ステップが募集の setup URL 設定を無視する」
のは本 issue とは別の既存ギャップ**（§10-5）。

### 1.5 ai-backend が第 3 の読み手である

`wing-ai-backend` は Prisma を使わず**独自の SQLAlchemy モデル**で同じテーブルを読む。

| 箇所 | 内容 |
|---|---|
| `app/models/job_interview_config.py:38-39` | `job_id = Column(String(191), ForeignKey("jobs.id"), unique=True, nullable=False)` |
| `app/models/job_interview_config.py:41` | `job_code = Column(String(191), unique=True, nullable=False)` |
| `app/models/job.py:67-69` | `interview_config = relationship("JobInterviewConfig", back_populates="job", uselist=False)` — **1 対 1 宣言** |
| `app/services/interview_config_resolver.py:88-95` | `query(JobInterviewConfig).filter(job_id == ..., deleted.is_(False)).first()` — 存在確認 |
| `app/services/interview_config_resolver.py:157-165` | 同上。**実際に面接設定を取り出す本体**。`order_by` 無しの `.first()` |
| `app/services/dialogue_manager.py:104-106` | `InterviewConfigResolver(db=db, job_id=job_id, scene=scene, ...)` — 渡されるのは `job_id` だけ |
| `app/api/v1/interview_response.py:125` | `job_id = request.jobId` |

**ステップという概念が一切無い。** config が行単位になった時点で `.first()` は非決定になり、
「どちらのアジェンダで面接されるか」が実行時に決まらなくなる。**ai-backend の改修は必須**（§5.4）。

一方で、`InterviewRequestModel`（`app/api/v1/interview_response.py:23-`）には既に
`sections: List[str]`（`:62-63`）があり、`requested_sections` として
`SectionTransitionManager`（`app/services/section_transition_manager.py:38, :65-73, :276-295`）に渡って
**config のセクション一覧を部分集合に絞り込む機構が既に動いている**。
`InterviewSession.sections Json`（`wing-frontend/prisma/schema.prisma:265`）と
`/v2/interview/selected/[sessionId]?sections=...`（`wing-frontend/src/app/v2/interview/selected/[sessionId]/page.tsx:26-28`）
がその入口で、E2E も存在する（`src/e2e/specs/flows/companies/qa-test-company/multi-sections/`）。
**この既存機構は代替案 B（§3.5）の土台になる。**
なお採用フローが使う `custom` シーンでは `sections` は常に空で、この機構は現状使われていない。

### 1.6 ローカル DB で確認した実データ（2026-07-27 時点）

`postgresql://localhost:5432/wing`（**SELECT のみ実行。書き込みはしていない**）。
**本番・staging のデータは未確認**（§11）。

| 観測 | 値 |
|---|---|
| `job_route_urls` 全行 | 2777 行（論理削除含む） |
| `flow_step_type = 'aiInterview'` の生存行 | 463 行 / 460 募集 |
| **AI 面接ステップの行数分布** | **463 ステップすべてがちょうど 3 行**（例外なし） |
| AI 面接ステップの URL パターン | 3 種のみ（下表） |
| `job_interview_configs` 全行 | 135 行（生存 28 / 論理削除 107）。`job_id` / `job_code` とも 135 通り |
| `job_interview_sections` | 412 行（生存 330） |
| **生存 config を持つ 28 募集のうち、AI 面接ステップも持つ募集** | **2 件のみ**。残り 26 件は**採用フローに AI 面接ステップが無い**（旧アジェンダ画面だけで作られた config） |
| `job_route_url_masters` | **0 行**（#2027 設計書 §10-4 / §11 の「master 経路」はローカルには存在しない） |

AI 面接ステップの URL パターン:

| パターン | 件数 |
|---|---|
| `/interview-setup/enter-name/` + `/interview-setup/camera-check` + `/v2/interview/custom/jsontyper` | 314 |
| `/interview-setup/enter-name/` + `/interview-setup/camera-check` + `/v2/interview/custom/customer-a-ap` | 109 |
| `/interview-setup/enter-name-only/mobile` + `/interview-setup/camera-check/mobile` + `/v2/interview/ap/custom/customer-a-ap_v2` | 40 |

**3 番目のパターンは 1 行目が 3 セグメント**（`/interview-setup/enter-name-only/mobile`）。
動的セグメントを足すときにセグメント深さが一定でないことを意味する（§3.2）。

採用フロー由来でない `/interview-setup/*` 行も残っている（`flow_step` / `flow_step_type` とも `NULL`）:
`/interview-setup/enter-name`（3 行）・`/interview-setup/browser-check`（2）・
`/interview-setup/select-interviewer`（2）・`/v2/interview/trial?stt=1`（1）。
最後のものは **URL にクエリを含む行**で、`normalize`（`route-plan-url-sync.ts:4`）がクエリを落とさないため
Route Plan とは永久に一致しない。

#### 「`aiInterview × 2` の募集が 3 件」の正体 — **issue の前提が誤り**

3 件は実在するが、**すべて E2E が作った論理削除済みの募集**である。

| `jobs.code` | `title` | `is_active` | `deleted` | セッション | 応募者 | `JobInterviewConfig` |
|---|---|---|---|---|---|---|
| `jsontyper-110e1c14-…` | `e2e-mix-add-xxxxxx` | false | **true** | 0 | 0 | **0 件** |
| `jsontyper-8f78a0ad-…` | `e2e-mix-add-xxxxxx` | false | **true** | 0 | 0 | **0 件** |
| `jsontyper-4e27a343-…` | `e2e-mix-add-xxxxxx` | false | **true** | 0 | 0 | **0 件** |

いずれも 2026-07-25 作成。フロー構成は 3 件とも完全に同一で、
「初期フローの AI 面接（`flowStep 6` / `stepTitle = 'AI面接'` / 行 id が小さい）」＋
「E2E が追加した AI 面接（`flowStep 4` / `stepTitle = '無題のAI面接'`）」という組み合わせ。
**「初期フローに AI 面接が入っている」ことがそのまま重複の原因**という §1.3 の指摘を裏づけている。

さらに、**`jobs.deleted = false` で絞ると同種ステップ 2 つ以上の募集は全種別でゼロになる**:

| `flow_step_type` | 生存 job での重複募集数 | 削除済み job を含めた数 |
|---|---|---|
| `aiInterview` | **0** | 3 |
| `movieSeminar` | **0** | 2 |
| `chat` | **0** | 2 |
| `personalInfo` | **0** | 2 |
| `form` | **0** | 2 |

11 組すべてが `e2e-dup-chat-share-*` / `e2e-dup-others-*` / `e2e-mix-add-*` という
**E2E 生成の論理削除済み募集**だった。
**#2027 設計書 §1.5 の「11 組」は `jobs.deleted` で絞っていない数**であり、
#2027 側のデータ移行の見積もりにも影響する（§10-6）。

---

## 2. 「1 ステップが 3 行」をどう扱うか

問い: #2027 の案D（`stepAccessUid` をパスに載せる）を適用するとき、**3 行すべてに識別子が要るのか、
先頭行だけでよいのか。**

### 2.1 結論: 3 行すべてに要る

Route Plan の位置合わせは**行単位**である（`routes[]` は `job_route_urls` の 1 行 = 1 エントリ）。
`decideUrlSyncAction`（`wing-frontend/src/libs/route-plan-url-sync.ts:38-71`）は

```ts
const matched = state.routes.findIndex((r) => normalize(r.url) === currentPath);  // :41
if (matched < state.currentIndex) return { action: 'sync-backward', index: matched, ... };  // :47-54
```

で**先頭一致**を取る。先頭行だけに uid を付けた場合を追うと:

```
routes: [0] /introduction
        [1] /interview-setup/enter-name/{uidA}     ← ステップA
        [2] /interview-setup/camera-check
        [3] /v2/interview/custom/jsontyper
        [4] /interview-setup/enter-name/{uidB}     ← ステップB
        [5] /interview-setup/camera-check          ← [2] と同一
        [6] /v2/interview/custom/jsontyper          ← [3] と同一
```

`currentIndex = 5` で `/interview-setup/camera-check` に着地 → `findIndex` は **2** を返す →
`2 < 5` → `sync-backward` で index 2 へ巻き戻る。**#2028 と同じ症状が 1 行ずれて再発する。**

先頭 2 行に付けて 3 行目を据え置いた場合も、`currentIndex = 6` で `/v2/interview/custom/jsontyper` に
着地したときに `findIndex` が 3 を返して同じことが起きる。
**したがって 3 行とも URL が一意でなければならない。**

### 2.2 新しい識別子は要らない — #2027 の行単位 uid をそのまま使う

#2027 の `stepAccessUid` は `JobRouteUrl` の**行**に付く `@member-10` カラム（#2027 設計書 §3、`:347`）。
AI 面接ステップの 3 行はそれぞれ別の uid を持つことになるが、**それで構わない**。

- **URL の一意化**（§2.1 の要件）は行ごとの uid で満たされる。
- **config の同一性**は「ステップ = `flowStep` グループ、その代表は `flowStepType` が非 NULL の先頭行」
  という既存の不変条件（§1.3）で解決する。3 行目のページは自分の行 → `(jobId, flowStep)` →
  同グループの `flowStepType IS NOT NULL` の行、と辿って**代表行の id** を得る。
  この行 id が `JobInterviewConfig.jobRouteUrlId` のキーになる。

「3 行に共通のステップ識別子（`stepGroupUid` 等）を新設する」案も考えられるが、

- `JobRouteUrl` に 2 つ目の識別子カラムが増える
- `flowStep` グループという既存の集約と二重管理になる（並び替え・削除で整合を保つ責任が増える）
- 3 行のうち代表行を決める処理は結局どこかに要る

ため**採らない**。ただし「代表行は `flowStepType` が非 NULL の行ちょうど 1 つ」という不変条件は
現在 DB 制約で守られていない（作成側のコードが守っているだけ）ので、
**解決関数を 1 箇所に置き、代表行が 0 件／2 件以上のときの挙動を明示する**こと（§5.3）。

### 2.3 3 行それぞれの URL 形

| # | 現在 | 変更後（推奨） | 必要な App Router ページ |
|---|---|---|---|
| 1 | `/interview-setup/enter-name/` | `/interview-setup/enter-name/{step_access_uid}` | `src/app/interview-setup/enter-name/[stepId]/page.tsx` |
| 2 | `/interview-setup/camera-check` | `/interview-setup/camera-check/{step_access_uid}` | `src/app/interview-setup/camera-check/[stepId]/page.tsx` |
| 3 | `/v2/interview/custom/{companyCode}` | `/v2/interview/custom/{companyCode}/step/{step_access_uid}` | `src/app/v2/interview/custom/[company]/step/[stepId]/page.tsx` |

3 行目だけ形が違う理由:

**`/v2/interview/custom/[company]/[sessionId]` が既に存在する**
（`wing-frontend/src/app/v2/interview/custom/[company]/[sessionId]/page.tsx`）。
素直に `/v2/interview/custom/{companyCode}/{step_access_uid}` にすると
**sessionId のスロットと衝突する**。どちらも UUID なので実行時に区別できない。
静的セグメント `step` を 1 つ挟んで深さ 5 にすれば衝突しない
（`[sessionId]` は深さ 4 のみにマッチする。`/v2/interview/custom/jsontyper/step` という
深さ 4 のパスは静的優先で `step` ディレクトリに解決されるが、sessionId は UUID なので実害は無い）。

新ページの中身は現行の `[company]/page.tsx:12-18` と同じ「セッション採番 → リダイレクト」で、
リダイレクト先も従来どおり `/v2/interview/custom/{company}/{sessionId}` でよい。
違いは **`step_access_uid` から代表行 → `JobInterviewConfig` を解決して
セッションに紐付ける**点（§5.4）。

2 行目 `/interview-setup/camera-check/[stepId]` は既存の静的な子 `camera-check/mobile/` と共存する。
Next.js は静的セグメントを優先するので `mobile` は従来どおり解決される（uid は UUID なので衝突しない）。

**`/interview-setup/enter-name-only/mobile` 系（40 ステップ）は別形**になる
（`/interview-setup/enter-name-only/mobile/{uid}` = 深さ 4）。URL テンプレートを
`Record<FlowStepType, string[]>` で一元化する #2027 の PR 6 では、この AP 用パターンが
**テンプレートに載っていない**（DB を直接書き換えたもの）ことに注意が要る（§10-5）。

### 2.4 middleware への影響

| 対象 | 影響 | 対応 |
|---|---|---|
| `middleware.ts:103` `/interview-setup/(.*)` | **影響なし**。`(.*)` が追加セグメントも拾う | 不要 |
| `middleware.ts:113` `/v2/interview/:path*` | **影響なし**。`:path*` が深さを問わない | 不要 |
| `authGuard`（`:26`） | **影響なし**（matcher 経由） | 不要 |
| **`mobileRedirect`（`:27`）** | **壊れる**（下記 2.4.1） | `EXCLUDED_PATHS` の照合を前方一致にする |
| `mobileInterviewRedirect`（`:25`） | **要確認**。`/v2/interview/*` を書き換えるため、深さ 5 の新パスをどう扱うか未検証（§11） | 実装時に確認 |
| `interviewSetupRedirect`（`:28`） | **発火しなくなる**（下記 2.4.2） | 挙動確認が要る |

#### 2.4.1 `mobileRedirect` の `EXCLUDED_PATHS` が完全一致

`wing-frontend/src/middleware/mobile-redirect.ts:6-17` は、スマートフォン・タブレットを
mobile-info ページへ飛ばさない例外パスを**ハードコードされた 8 個のリスト**で持ち、
`:27` の `EXCLUDED_PATHS.includes(req.nextUrl.pathname)` で**完全一致**照合している。

```
'/interview-setup/enter-name',   '/interview-setup/enter-name-and-adviser',
'/interview-setup/enter-name-only', '/interview-setup/enter-name-with-applicant-id',
'/interview-setup/enter-name-with-birthday', '/interview-setup/enter-name-school-name',
'/interview-setup/tutorial/enter-name', '/interview-setup/tutorial/enter-name-with-applicant-id',
```

`/interview-setup/enter-name/{uid}` はこのリストに**一致しない**ため、
`ENABLE_SMARTPHONE_SUPPORT` が有効でない環境では**モバイル・タブレットの応募者が
氏名入力画面に入れなくなる**（mobile-info へリダイレクトされる）。
issue にも #2027 設計書にも記載が無い。**URL 変更 PR と同一 PR で照合を前方一致に直すこと。**

#### 2.4.2 `interviewSetupRedirect` は発火しなくなる

`interviewSetupRedirect`（`wing-frontend/src/middleware/interview-setup-redirect.ts`）は
`:44` の `pathname !== NEXT_PUBLIC_ENTRY_URL` で早期 return する。
1 行目が `/interview-setup/enter-name/{uid}` になると `NEXT_PUBLIC_ENTRY_URL`（`/interview-setup/enter-name`）と
一致しなくなるので、**ステップ遷移時にはこの middleware が動かなくなる**。

これは壊れるのではなく、むしろ整理される:

- 応募者が**エントリ URL に素で着地**したとき（ログイン callback 等）は従来どおり `:44` を通過し、
  `:74` の `isRoutePlanUrl` が false（どの route も uid 付きなので一致しない）→ `:80` で
  `/controller/entry` へリダイレクト。**これは現在の「marker 無し = 直アクセス」と同じ正しい挙動**。
- コントローラが Route Plan の `/interview-setup/enter-name/{uid}` へ遷移させたときは `:44` で
  素通りするので、`ROUTE_PLAN_MARKER_QUERY_KEY` による無限ループ抑止
  （`wing-frontend/.claude/work/20260619-routeplan-original-intent.md` が背景）が
  **AI 面接ステップについては不要になる**。

一方で `:83-85` の「`routeUrls` が無い募集 → `job.interviewSetupUrl` へ」の経路は**そのまま残る**。
採用フローを使わない募集がこの経路を使い続けるため、**旧静的ページ（`enter-name` / `camera-check` 等）は
撤去できない**（§3.4）。

**`:74` の比較は壊れない。** 参照する `routeUrls` は `getRouteUrlsExtension`
（`route-urls-extension.ts:60-108`）を通った**解決済み**の URL だからである。
ただし `{step_access_uid}` の解決を `resolveServerSidePlaceholders`（`:39-58`）に**相乗りさせない**
という #2027 設計書 §7-5 の制約はここでも守る必要がある。`:43-44` の
「`{seminar_access_uid}` を含む行が無ければ早期 return」に引っかかると `{step_access_uid}` が
未解決のまま `:74` に届き、**全応募者が `/controller/entry` へ飛ばされる**（フロー全体が回らなくなる）。

### 2.5 ハードコードされた遷移先が大量にある

`wing-frontend` の非テストコードに `/interview-setup/*` のリテラルが **115 箇所**ある。
そのうち特に重いのが**面接後の「もう一度受験する」導線**で、
`pushWithQuery('/interview-setup/camera-check')` が **52 箇所 / 29 ファイル**に散在している
（`src/components/contents/result/*` / `thank-you/*` / `custom-result/*`（企業別: solasto・humanage・
customer-a・skylark・sonar-ats・chiba-u・unext-hd・city-odawara・city-city-a・momotaro・east-ntt 等）/
`interview-screen-mobile.tsx:792` / `start-recording-modal.tsx:30` ほか）。

これらは **Route Plan を経由しない直接遷移**で、飛び先は uid の無い静的 `camera-check` ページである。

- **壊れはしない**（静的ページを残すので 404 にはならない）
- しかし遷移後の pathname は Route Plan のどの route とも一致せず `matched === -1` → `noop`
  （`route-plan-url-sync.ts:43-44`）。**応募者は Route Plan の外に出たまま再受験する**
- 現状でも同じ挙動（`/interview-setup/camera-check` は route[2] と一致するので、
  むしろ**今は一致してしまい `sync-backward` が起きうる**）。uid 化するとこの偶発的な一致が消える

**この 52 箇所を uid 付きに書き換えるのは現実的でないし、その必要もない。**
ただし「再受験導線は Route Plan の管理外」という前提を設計として明示し、
uid 化後に再受験がどう振る舞うかを QA 項目に入れること（§10-8）。
`ATS` 経由の enter-name パス（`src/libs/ats/get-enter-name-path.ts:3, :7`）も同様に
Route Plan 外の直接遷移である。

---

## 3. スキーマ変更案

### 3.1 推奨 — 案 A: `JobInterviewConfig` を行単位にする

```prisma
model JobInterviewConfig {
  id                   BigInt   @id @default(autoincrement())
  jobId                String   @member-12("job_id") @member-11VarChar(191)      // @member-10 を撤廃
  jobCode              String   @member-12("job_code") @member-11VarChar(191)    // @member-10 を撤廃
  // 属する採用フローのステップ代表行。NULL = 旧データ、または採用フローに属さない募集単位の config。
  jobRouteUrlId        BigInt?  @member-10 @member-12("job_route_url_id")     // ← 追加
  // ...（他の既存フィールドは変更なし）
  job                  Job          @member-13(fields: [jobId], references: [id])
  jobRouteUrl          JobRouteUrl? @member-13(fields: [jobRouteUrlId], references: [id])  // ← 追加
  jobInterviewSections JobInterviewSection[]

  @@index([jobId])          // ← 撤廃した unique の代わり（フォールバック GET 用）
  @@index([jobCode])        // ← 同上
  @@map("job_interview_configs")
}

model JobRouteUrl {
  // ...
  interviewConfig JobInterviewConfig?   // ← 追加（1 行 : 0..1 config）
}

model Job {
  // ...
  interviewConfig JobInterviewConfig[]  // ← 単数から配列へ（schema.prisma:98）
}

model JobInterviewSection {
  // ...
  @@index([jobInterviewConfigId])  // ← 追加（現状インデックスが 1 つも無い。config 数が増えるため）
}
```

設計上のポイント:

- **`jobRouteUrlId` は nullable のまま恒久維持する。** 生存 config 28 件のうち **26 件は
  採用フローに AI 面接ステップを持たない**（§1.6）。旧アジェンダ画面
  （`src/app/(entry)/jobs/[jobCode]/dashboard/agenda/ai-interview/page.tsx`）だけで作られた config が
  多数派なので、NOT NULL にはできない。`NULL` の意味は
  **「採用フローのステップに属さない、募集単位の代表 config」**と定義する。
- **`jobRouteUrlId` は単一カラムの `@member-10`。** Postgres は NULL 同士を衝突させないので、
  「1 行につき config は最大 1 件」を保証しつつ NULL の募集単位 config を複数残せる
  （#2027 の `JobEntryMovieConfig.jobRouteUrlId` と同じ方針）。
- **`jobId` の `@member-10` 撤廃は最後にする。** 撤廃した瞬間に「1 募集 1 config」の DB 保証が消え、
  旧コードが 2 件目を作りうるため（§6 の M3）。
- **`jobCode @member-10` は同時に落とす。** 単独で残すと `jobId` を複数化しても `jobCode` で弾かれる。
  なお `jobCode` を検索キーに使っているコードは**三リポジトリのどこにも無い**（§4.3）。

### 3.2 `jobRouteUrlId` が指すのは「ステップの代表行」

AI 面接ステップは 3 行あるが、config が紐付くのは **`flowStepType = 'aiInterview'` を持つ先頭行だけ**（§2.2）。
2 行目・3 行目の行 id は `jobRouteUrlId` に入らない。

- 3 行目のページ（`/v2/interview/custom/[company]/step/[stepId]`）は
  自分の uid → 自分の行 → `(jobId, flowStep)` → 代表行 → `jobRouteUrlId` で config、と 2 段で辿る。
- 1 行目のページ（`/interview-setup/enter-name/[stepId]`）は自分がすでに代表行なので 1 段。

### 3.3 代替案 B: config は 1 件のまま、ステップごとに「使うセクション」を選ぶ

**採らないが、記録しておく価値がある。**

§1.5 のとおり、ai-backend には `requested_sections` による**セクション部分集合の選択機構が既にある**。
これを使うと `JobInterviewConfig` を分割せずに「ステップ A ではガクチカと強み、ステップ B では志望動機」
という作り分けができる。

| | 案 A（config 行単位化） | 案 B（セクション部分集合） |
|---|---|---|
| `JobInterviewConfig` のスキーマ変更 | 必要（unique 撤廃 + FK） | **不要** |
| ステップごとの保存先 | config 行そのもの | **新規に要る**（`job_route_urls` に列 or 中間テーブル） |
| ai-backend の改修 | 必須（§5.4） | 小（`sections` を渡すだけ。機構は既存） |
| ステップごとに変えられるもの | `name` / `description` / `interviewSettings` / `llmModelVersion` / セクション構成すべて | **セクションの部分集合のみ** |
| 同じセクションを 2 ステップで別設定に | できる | **できない**（`initialQuestion` / `depthMin` / `depthMax` は section 行が 1 つなので共有） |
| 既存 UI（アジェンダ編集）の変更 | 中（config を切り替えて表示） | 大（「このステップで使う項目」の選択 UI が新規） |

**案 A を推す理由**: 案 B は「2 つの AI 面接で深掘り時間や初期質問を変えたい」という
ごく自然な要求に構造的に応えられない。ステップごとに独立した設定を持てることが本 issue の要件なので、
部分集合では要件を満たしきらない。ただし**案 B のほうが ai-backend への波及が小さい**のは事実で、
「まず案 B、必要になったら案 A」という段階論もありうる（§10-2）。

### 3.4 旧 URL / 旧ページの扱い

**静的ページは撤去しない。** #2027 の chat / form とは事情が違い、恒久的に残す必要がある:

1. **採用フローを持たない募集**が `Job.interviewSetupUrl` 経由で
   `/interview-setup/enter-name-only` などに直接飛ばされる（`interview-setup-redirect.ts:83-85`）。
2. `/interview-setup/*` にはチュートリアル・partner-b（`(partner-b)/try/interview-setup/*`）・
   loginless など**採用フロー外の導線が多数**ある（§1.4）。
3. 進行中の応募者の Route Plan は sessionStorage にしかなく企業側の変更に追従しない
   （`wing-frontend/src/app/providers/route-plan-provider.tsx:214-215`）。

したがって `[stepId]` 動的セグメントは**静的ページの子として追加する**だけで、既存ページはそのまま。

---

## 4. `@member-10` 撤廃の影響範囲

`jobId @member-10`（`schema.prisma:767`）と `jobCode @member-10`（`:768`）を外すと、Prisma の型が変わる:

- `jobInterviewConfig.findUnique({ where: { jobId } })` / `update({ where: { jobId } })` /
  `upsert({ where: { jobId } })` が**型エラー**になる（`where` に unique 入力が要る）
- `Job.interviewConfig` が `JobInterviewConfig?` → `JobInterviewConfig[]` になり、
  `select: { interviewConfig: true }` の結果が**配列**になる

### 4.1 company-web — コンパイルエラー 8 箇所

| # | 箇所 | 現在の呼び出し | 移行後 |
|---|---|---|---|
| 1 | `src/libs/interview-config.server.ts:140-143` | `tx.jobInterviewConfig.findUnique({ where: { jobId: job.id, deleted: false } })` | `findFirst` + 決定的 `orderBy` / 行単位キー |
| 2 | 同 `:277-280` | `findUnique({ where: { jobId, deleted: false } })`（`updateInterviewConfigTitle`） | 同上 |
| 3 | 同 `:316-320` | `findUnique({ where: { jobId: job.id, deleted: false } })`（`getInterviewConfig`） | 同上 |
| 4 | `src/app/api/companies/[companyCode]/jobs/[jobCode]/interview-config/route.ts:227-230` | `tx.jobInterviewConfig.findUnique({ where: { jobId: job.id } })`（PUT。**`deleted` で絞っていない**） | §4.4 参照 |
| 5 | 同 `:370-373` | `findUnique({ where: { jobId: job.id, deleted: false } })`（DELETE） | 同上 |
| 6 | `.../interview-config/swap/route.ts:45-48` | `findUnique({ where: { jobId: job.id, deleted: false } })` | 同上 |
| 7 | `.../interview-config/[sectionId]/route.ts:91-94` | `findUnique({ where: { jobId: job.id, deleted: false } })` | 同上 |
| 8 | `.../jobs/[jobCode]/route.ts:364-367` | `tx.jobInterviewConfig.update({ where: { jobId: existingJob.id }, data: softDelete })` | **`updateMany`**（募集削除時に全 config を落とす） |

### 4.2 company-web — 型は通るが挙動が変わる 2 箇所（**危険**）

| # | 箇所 | 内容 |
|---|---|---|
| 9 | `.../jobs/[jobCode]/route.ts:332` + `:363` | `select: { interviewConfig: true }` の結果が配列になる。`:363` の `if (existingJob.interviewConfig)` は **空配列でも truthy** なので、config が 1 件も無い募集でも `:364` に入る。`:364` は型エラーになるので気づけるが、`updateMany` に直したあと `:363` の判定を配列長に直し忘れると**無害だが無意味な UPDATE** が残る |
| 10 | `.../duplicate/route.ts:21` + `:93` + `:98-99` | 同じく `select: { interviewConfig: true }` → 配列。`:93` の `if (originalJob.interviewConfig)` は空配列でも truthy、`:98-99` の `.name` / `.description` は**型エラー**。複製処理は**全 config をループしてコピーする**形に直す必要がある |

**複製の既存バグ（本 issue 由来ではない）**: `duplicate/route.ts:94-101` は `JobInterviewConfig` を作るが
**`jobInterviewSections` をコピーしていない**。募集を複製するとアジェンダの箱だけができて項目が全部消える。
行単位化とは独立の不具合なので別 issue が要る（§10-4）。

### 4.3 型は通り挙動も変わらない箇所（参考）

`id` を使う操作なので影響なし: `interview-config.server.ts:146`（create）/ `:286`（update by id）/
`interview-config/route.ts:236`（update by id）/ `:260`（create）/ `:289-290`（findUnique by id）/
`:394`（update by id）/ `duplicate/route.ts:94`（create）。

**`jobCode` を検索キーにしているコードは三リポジトリのどこにも無い。**
（`JobInterviewConfig.jobCode` / `job_interview_configs.job_code` を `where` に使う箇所を
company-web・wing-frontend・ai-backend で全文検索して 0 件。ai-backend の
`Index("ix_job_interview_configs_job_code", "job_code")`（`app/models/job_interview_config.py:81`）は
インデックス宣言のみ。）
したがって **`jobCode @member-10` の撤廃はクエリ面ではノーリスク**。

### 4.4 「削除 → 復活」パターンが成立しなくなる

`interview-config/route.ts:227-244` の PUT は

```ts
const existingConfig = await tx.jobInterviewConfig.findUnique({ where: { jobId: job.id } });  // :227-230  deleted で絞らない
if (existingConfig) {
  await tx.jobInterviewConfig.update({ where: { id: existingConfig.id },
    data: { name, description, deleted: false, deletedAt: null } });                          // :236-244  ← 復活
```

と、**論理削除済みの config を掘り起こして再利用する**。これは `jobId @member-10` が
「論理削除行も含めて 1 募集 1 行」を保証しているから成立している（ローカル DB の 135 行 = 135 募集がその証拠）。

unique 撤廃後は「同じ募集に論理削除済み config が複数ある」状態が起こりうるので、
**復活させるのか新規作成するのかを明示的に決める必要がある**。
推奨は **`jobRouteUrlId` が一致する生存 config のみを対象にし、無ければ新規作成**
（論理削除行は掘り起こさない）。DELETE（`:347-408`）とペアで挙動を揃えること。

### 4.5 wing-frontend — コンパイルエラー 2 箇所

**アプリケーションコードは `JobInterviewConfig` を一切触っていない。** 影響は seed のみ。

| # | 箇所 | 内容 |
|---|---|---|
| 11 | `prisma/seeds/development/seed-from-json.ts:198-202` | `prisma.jobInterviewConfig.upsert({ where: { jobId: dbJob.id }, ... })` |
| 12 | `prisma/seeds/production/seed-from-json.ts:195-199` | 同上 |

加えて `prisma/types.ts:49` の `interviewConfig?: JobInterviewConfigJson | null` は
**jobs.json が 1 募集 1 config しか表現できない**ことを意味する。行単位化するなら
配列にするか、「NULL 紐付けの募集単位 config」だけを seed で作る割り切りにする（§10-3）。

（`src/` 内に大量にヒットする `interviewConfig` は `src/hooks/use-interview-config.ts` の
クライアント側設定（`Job.interviewScene` / `interviewUrl` 由来）で、Prisma のモデルとは無関係。）

### 4.6 wing-ai-backend — 3 箇所（**issue 未記載**）

| # | 箇所 | 内容 | 影響 |
|---|---|---|---|
| 13 | `app/models/job_interview_config.py:38-39` | `job_id = Column(..., unique=True, ...)` | 宣言の不整合。SQLAlchemy は DDL を発行しないので実行時エラーにはならないが、モデルが嘘になる |
| 14 | `app/models/job_interview_config.py:41` | `job_code = Column(String(191), unique=True, ...)` | 同上 |
| 15 | `app/models/job.py:67-69` | `relationship("JobInterviewConfig", back_populates="job", uselist=False)` | **`uselist=False` は 1 対 1 宣言**。行が複数返ると SQLAlchemy が警告を出し、どれが入るか非決定 |

さらに**挙動そのものを直す必要がある** 2 箇所:

| 箇所 | 内容 |
|---|---|
| `app/services/interview_config_resolver.py:88-95` | `filter(job_id == ..., deleted.is_(False)).first()` — 存在確認 |
| `app/services/interview_config_resolver.py:157-165` | 同上。**設定本体を取り出す。`order_by` 無しの `.first()` = 非決定** |

`InterviewConfigResolver` に渡るのは `job_id` だけ（`app/services/dialogue_manager.py:104-106`、
`app/api/v1/interview_response.py:125`）。**ステップを指す値を受け渡す経路が存在しない。**

### 4.7 件数まとめ

| リポジトリ | コンパイルエラー | silent な挙動変化 | 挙動の作り直しが要る |
|---|---|---|---|
| company-web | **8** | **2**（#9・#10 の truthiness） | PUT の復活パターン（§4.4）/ 複製（#10） |
| wing-frontend | **2**（seed） | 0 | seed の JSON 形（`prisma/types.ts:49`） |
| wing-ai-backend | 0（Python なので静的には落ちない） | **3**（モデル宣言）+ **2**（`.first()` が非決定） | 設定解決へのステップ受け渡し（新規） |

---

## 5. migration 手順

### 5.1 wing-frontend の `prisma/migrations/` 命名規則（実際に確認）

- ディレクトリ名 = `<14 桁タイムスタンプ>_<snake_case の説明>` / 中身は `migration.sql` 1 本。全 86 ディレクトリ + `migration_lock.toml`
- `prisma migrate dev` の秒精度タイムスタンプと手書きの `HHMM00` 形式が混在
  （`20260713000000_add_group_master_min_count` / `20260720000000_add_entry_movie_question_disqualify_message` /
  `20260721170000_add_job_applicant_client_entry_id`）。順序が保たれれば手書きでよい
- `job_interview_configs` を作った migration は
  `20260204132115_add_interview_flow_settings/migration.sql`。
  **落とすインデックスの実名はここで確認できる**:
  `job_interview_configs_job_id_key` / `job_interview_configs_job_code_key`
- データ移行を `migration.sql` に直接書く前例あり
  （`20260721170000_add_job_applicant_client_entry_id` / `20260701041950_uemaa_choice_to_selected_choice_ids`）

### 5.2 発行する migration

| | ディレクトリ名（案） | 内容 | 旧コードでの安全性 |
|---|---|---|---|
| **N1** | `<ts>_add_job_route_url_id_to_job_interview_config` | `job_route_url_id` 追加（nullable）+ FK + unique index + `(job_id)` / `(job_code)` index + `job_interview_sections(job_interview_config_id)` index + backfill | 安全（旧コードは新カラムを見ない） |
| **N2** | `<ts>_drop_job_interview_config_job_id_job_code_unique` | `jobId` / `jobCode` の unique 撤廃 | **三アプリの切替完了後のみ**（不可逆に近い） |

```sql
-- N1
-- AlterTable
ALTER TABLE "job_interview_configs" ADD COLUMN "job_route_url_id" BIGINT;

-- AddForeignKey
ALTER TABLE "job_interview_configs"
  ADD CONSTRAINT "job_interview_configs_job_route_url_id_fkey"
  FOREIGN KEY ("job_route_url_id") REFERENCES "job_route_urls"("id")
  ON DELETE SET NULL ON UPDATE CASCADE;

-- CreateIndex（1 行 : 最大 1 config。NULL は複数許容される）
CREATE UNIQUE INDEX "job_interview_configs_job_route_url_id_key"
  ON "job_interview_configs"("job_route_url_id");

-- CreateIndex（撤廃予定の unique の代わり。募集単位フォールバック GET 用）
CREATE INDEX "job_interview_configs_job_id_idx"   ON "job_interview_configs"("job_id");
CREATE INDEX "job_interview_configs_job_code_idx" ON "job_interview_configs"("job_code");

-- CreateIndex（config 数が増えるため。現状 job_interview_sections にインデックスが 1 つも無い）
CREATE INDEX "job_interview_sections_job_interview_config_id_idx"
  ON "job_interview_sections"("job_interview_config_id");

-- Backfill: §6 を参照（ローカルでは対象 2 件）
```

```sql
-- N2（三アプリの切替完了後）
DROP INDEX "job_interview_configs_job_id_key";
DROP INDEX "job_interview_configs_job_code_key";
```

**N2 は巻き戻しにくい**（撤廃後に重複 config が作られると unique を復活できない）。実行前に:

```sql
SELECT "job_id", count(*) FROM "job_interview_configs" GROUP BY 1 HAVING count(*) > 1;
SELECT "job_code", count(*) FROM "job_interview_configs" GROUP BY 1 HAVING count(*) > 1;
```

**URL 書き換えの migration は #2038 では発行しない。** AI 面接ステップ 3 行への
`{step_access_uid}` 付与は #2027 の M2（`20260725` 設計書 §6.4）の `WHERE` 条件を拡張する形にする
（`flow_step_type IN ('chat','form','personalInfo','entryMovie')` に `aiInterview` を足し、
3 行目・2 行目は `flow_step` グループ単位で拾う）。**#2027 と別々に URL を書き換えると
中途半端に uid が付いた行が混在する**ため、1 本にまとめること（§8）。

### 5.3 発行手順

```bash
# wing-frontend で（.claude/skills/prisma/SKILL.md に準拠）
npx prisma migrate dev --name add_job_route_url_id_to_job_interview_config
```

生成された `migration.sql` は必ず手で確認し、backfill（§6）と追加インデックスを書き足す。
チェックリスト:

- [ ] `prisma/schema.prisma`（§3.1 の 4 モデル）
- [ ] `prisma/migrations/`
- [ ] `prisma/seeds/{development,production}/seed-from-json.ts` の `upsert`（§4.5 #11・#12）
- [ ] `prisma/types.ts:49`（`interviewConfig` の JSON 形）
- [ ] `npx prisma generate`
- [ ] company-web へ schema 同期

### 5.4 company-web への同期

`.claude/skills/schema-sync` に準拠。**company-web で `prisma migrate` は使わない。**

```bash
cd wing-1/services/company-web
npm run db:setup          # wing-frontend(main) から schema 同期 + prisma generate
git status && git diff services/company-web/prisma/schema.prisma
```

`db:setup` は共有フロントコンポーネント・アセットも同期するため、想定外差分が混ざっていないか確認する。

### 5.5 ai-backend の改修

**#2038 の中で最も設計が固まっていない部分**（§10-1）。必要なのは:

1. `app/models/job_interview_config.py:38-41` の `unique=True` を外し、
   `job_route_url_id` カラムを追加する
2. `app/models/job.py:67-69` の `uselist=False` を外す（`interview_config` → 配列）
3. 設定解決にステップを渡す経路を作る。候補:
   - **(a) `job_interview_config_id` を面接リクエストに載せる** — wing-frontend が
     セッション作成時に解決して保持し、`InterviewRequestModel` に足す。
     ai-backend は id 直引きになるので `.first()` の非決定が消える。**推奨**
   - (b) `job_route_url_id` を載せて ai-backend 側で config を引く — ai-backend が
     `job_route_urls` を知る必要が出る（現在は知らない）
   - (c) 既存の `sections`（`app/api/v1/interview_response.py:62-63`）に相乗りする — §3.5 の案 B 相当

(a) を採ると **ai-backend の変更は「モデル宣言の修正 + id 引き 1 箇所」で済む**。
`InterviewSession` に config を紐付ける列（`jobInterviewConfigId`）を足す案も含め、§10-1 で決める。

---

## 6. 既存データ移行

### 6.1 移行対象は事実上ゼロ

§1.6 のとおり:

- **`aiInterview × 2` の 3 募集は論理削除済みの E2E 生成物**で、`JobInterviewConfig` を 1 件も持たない
- 生存 config 28 件のうち、採用フローに AI 面接ステップを持つ募集は **2 件だけ**
- 残り 26 件は AI 面接ステップを持たない募集の config → **`jobRouteUrlId = NULL` のまま残す**のが正しい

したがって backfill が実際に紐付けるのは**ローカルで 2 行**。

```sql
-- Backfill: 生存 config を、同じ募集の AI 面接ステップ代表行へ紐付ける。
-- 代表行が無い config（旧アジェンダ画面だけで作られたもの）は NULL のまま残す。
UPDATE "job_interview_configs" c
SET "job_route_url_id" = r."id"
FROM (
  SELECT DISTINCT ON ("job_id") "id", "job_id"
  FROM "job_route_urls"
  WHERE "deleted" = false AND "flow_step_type" = 'aiInterview'
  ORDER BY "job_id", "flow_step" NULLS LAST, "order", "id"
) r
WHERE c."deleted" = false
  AND c."job_id" = r."job_id";
```

- `DISTINCT ON ("job_id")` で 1 募集 1 行に絞るので、`job_route_url_id` の unique に違反しない
- 削除済み募集の 3 件は config を持たないので、そもそも `UPDATE` の対象に入らない
- 論理削除済み config 107 件は `c."deleted" = false` で除外（掘り起こさない）

検証クエリ:

```sql
-- 紐付いた件数（ローカル期待値: 2）
SELECT count(*) FROM job_interview_configs WHERE deleted=false AND job_route_url_id IS NOT NULL;
-- NULL のまま残る件数（ローカル期待値: 26）
SELECT count(*) FROM job_interview_configs WHERE deleted=false AND job_route_url_id IS NULL;
-- 紐付け先の重複が無いこと（0 行であること）
SELECT job_route_url_id, count(*) FROM job_interview_configs
WHERE job_route_url_id IS NOT NULL GROUP BY 1 HAVING count(*)>1;
```

### 6.2 既存の重複ステップ（3 募集）の扱い

**何もしない。** 3 件とも `jobs.deleted = true` / `is_active = false` / セッション 0 / 応募者 0 で、
企業からも応募者からも到達できない。削除 SQL を書く価値がない。

ただし **E2E が同じデータを毎回作り続ける**点は別途対処が要る。
`e2e-mix-add-*` を生成する spec は現在の `src/e2e/` には見当たらない
（削除済みか別ブランチ）ので、短期緩和策（§7）を入れると
**その E2E は「AI 面接を 2 つ追加できない」ことで失敗する可能性がある**。§10-7。

### 6.3 本番データの確認クエリ（実装前に必ず流す）

```sql
-- ① 生存募集で AI 面接ステップが 2 つ以上あるもの
SELECT j.code, j.title, j.is_active, count(*) AS ai_steps
FROM job_route_urls r JOIN jobs j ON j.id = r.job_id
WHERE r.deleted = false AND j.deleted = false AND r.flow_step_type = 'aiInterview'
GROUP BY 1,2,3 HAVING count(*) > 1;

-- ② AI面接ステップの行数が 3 でないもの（3 行前提が崩れていないか）
WITH ai AS (SELECT job_id, flow_step FROM job_route_urls
            WHERE deleted=false AND flow_step_type='aiInterview' AND flow_step IS NOT NULL)
SELECT a.job_id, a.flow_step, count(r.id) AS rows_in_step
FROM ai a JOIN job_route_urls r
  ON r.job_id=a.job_id AND r.flow_step=a.flow_step AND r.deleted=false
GROUP BY 1,2 HAVING count(r.id) <> 3;

-- ③ AI面接ステップの URL パターン一覧（テンプレート一元化の対象を洗い出す）
WITH ai AS (SELECT job_id, flow_step FROM job_route_urls
            WHERE deleted=false AND flow_step_type='aiInterview' AND flow_step IS NOT NULL)
SELECT string_agg(r.url, ' | ' ORDER BY r."order") AS pattern, count(*)
FROM ai a JOIN job_route_urls r
  ON r.job_id=a.job_id AND r.flow_step=a.flow_step AND r.deleted=false
GROUP BY a.job_id, a.flow_step;

-- ④ 生存 config と AI面接ステップの対応
SELECT (SELECT count(*) FROM job_route_urls r
        WHERE r.job_id=c.job_id AND r.deleted=false AND r.flow_step_type='aiInterview') AS ai_steps,
       count(*) AS configs
FROM job_interview_configs c WHERE c.deleted=false GROUP BY 1;
```

②の結果が空でなければ §2 の「3 行構成」前提が崩れるので、設計から見直しが要る。

---

## 7. 短期の緩和策 — 「AI 面接ステップは 1 募集 1 つまで」

恒久対応（§3〜§6）は三リポジトリにまたがり重い。先に UI で作れなくする。

### 7.1 設計

新規募集は作成時点で AI 面接ステップを 1 つ持つ（`src/libs/job-route-urls.server.ts:323-353`）ので、
実質「**AI 面接は追加できない**」になる。ステップ削除で 0 個にすれば再び追加できる。

| 層 | 変更 | 箇所 |
|---|---|---|
| UI | 「ステップを追加」メニューで AI 面接を選べなくする | `src/components/shared/add-step-button/add-step-button.tsx:12-34` に `disabledTypes?: FlowStepType[]` を足し、`:25-31` の `Dropdown.Item` を非活性にする。理由（「AI面接は1つまで追加できます」等）をツールチップか副文で出す |
| UI | 既存ステップの種別から `disabledTypes` を作る | `src/components/contents/recruitment-flow/recruitment-flow.tsx:413` の `<AddStepButton onSelect={handleAddStep} />` に渡す。`steps` が同スコープにある |
| hook | クライアント側の最終ガード | `addStep`（`src/components/contents/recruitment-flow/hooks/use-recruitment-flow-step.hook.ts:302-353`）の冒頭で、取得した `rows`（`:308`）に `flowStepType === 'aiInterview'` が既にあれば追加せずエラーにする。UI を素通りされた場合の保険 |
| API | サーバー側の最終ガード | `POST /api/companies/{companyCode}/jobs/{jobCode}/job-route-urls`（`src/libs/job-route-urls.server.ts:429-435` の `createJobRouteUrl`。募集を引いた `:434-435` の直後）で、`flowStepType = 'aiInterview'` の行を作るときに既存の生存行を数え、1 件以上あれば **409** を返す。既存の「`order` 重複で 409」（`:443`）と同じ形にできる |

**API ガードを入れる理由**: ステップ追加はクライアントが行単位 API を合成して行う非アトミックな処理
（`use-recruitment-flow-step.hook.ts:302-353` のコメント参照）なので、UI だけでは二重送信・並行編集を防げない。

**テンプレート作成経路は対象外でよい。** `RECRUITMENT_FLOW_TEMPLATES`
（`src/types/recruitment-flow.ts:98-125`）の AI 面接テンプレートは `AI_INTERVIEW × 1`（`:105-114`。AI 面接は `:111`）、
録画選考テンプレートは AI 面接を含まない（`:115-124`）。かつテンプレート作成はステップ 0 件の
募集からしか到達しない。

### 7.2 既存の `aiInterview × 2` 募集の扱い — **仕様判断は不要**

issue は「既存 3 件があるため、警告のみ / 保存不可の仕様判断が必要」としているが、
§1.6 のとおり**3 件はすべて論理削除済みの E2E 生成物**で、企業ユーザーが開くことはない。
ローカルでは生存募集に重複ゼロ。**したがって既存データ向けの警告・保存不可の設計は要らない。**

ただし **本番で①（§6.3）が 0 行であることを確認してから**この判断を確定すること（§11）。
本番に生存する重複募集があった場合の推奨は:

- **保存不可にはしない**（既存フローの編集を丸ごと塞ぐと運用が詰む）
- ステップ一覧の該当ステップに警告表示を出し、**削除だけは通す**
- 追加は §7.1 のガードで塞がるので、重複が増えることはない

### 7.3 緩和策で解けないこと

- **既に 2 つある募集は直らない**（応募者は依然 2 つ目に到達できない）
- **旧アジェンダ画面**（`src/app/(entry)/jobs/[jobCode]/dashboard/agenda/ai-interview/page.tsx`）は
  採用フローと同じ config を編集する。1 ステップに制限すれば「どちらの画面から編集しても同じ 1 件」で
  一貫するので、**緩和策の期間中はむしろ整合が取れている**

---

## 8. #2027 との依存関係

**結論: 短期緩和策（§7）は完全に独立して進められる。恒久対応は #2027 の一部に依存する。**

| #2038 の作業 | #2027 への依存 | 理由 |
|---|---|---|
| 短期緩和策（§7） | **なし** | company-web の UI・hook・API だけ。schema も URL も触らない |
| `JobInterviewConfig.jobRouteUrlId` 追加 + unique 撤廃（§3.1・§5.2） | **なし**（テーブルが別） | `JobEntryMovieConfig` とは無関係。単独で migration を出せる |
| AI 面接 3 行への `{step_access_uid}` 付与（§2.3） | **#2027 PR 1 と PR 3 の後** | PR 1 = `job_route_urls.step_access_uid` カラム追加、PR 3 = `{step_access_uid}` のサーバー解決。この 2 つが無いと uid そのものが存在しない |
| 応募者側の動的セグメントページ（§2.3） | **#2027 PR 3 の後** | 同上 |
| URL 書き換え migration | **#2027 PR 9（M2）と同一 PR にまとめる** | 別々に書き換えると uid 付き行と無し行が混在する（§5.2） |
| 企業側 UI がステップを識別して config を出し分ける | **#2027 PR 7 の後** | ステップ id が `step-${flowStep}` の合成値のまま（`src/libs/recruitment-flow.server.ts:34-35`）では、右カラムに行 id を渡せない。PR 7 がこれを行 id ベースに変える |
| ai-backend の改修（§5.5） | **なし** | 別リポジトリ・別レイヤー |

つまり **#2038 は #2027 の完了を待つ必要はない**。PR 1・3・7 が入った時点で URL と UI の作業に着手でき、
config スキーマ側と ai-backend 側は今すぐ並行して進められる。

**#2039（動画説明会）との関係**: #2039 は `SeminarInfo.jobRouteUrlId` を足して
URL の形を変えずに解く方針（issue 本文）で、#2038 とは独立。ただし
「`jobRouteUrlId` を各設定テーブルに足す」という同じ形をとるので、
**カラム名・FK の `ON DELETE` 挙動・NULL の意味づけを 3 つの issue で揃える**こと。

---

## 9. PR 分割案

`.claude/skills/release-strategy` の「安全な追加を先にマージし、既存変更は検証後」に従う。
リスク: **低 = DB の additive 変更・新規ファイル / 中 = 既存コード変更 / 高 = 既存ロジック変更**。

### フェーズ 1: 短期緩和策（#2027 非依存・即着手可）

| PR | リポジトリ | 内容 | リスク | 依存 |
|---|---|---|---|---|
| **1** | wing | **`createJobRouteUrl` に「AI 面接は 1 募集 1 つ」ガード**（409）+ サーバーテスト | 中 | — |
| **2** | wing | **`AddStepButton` に `disabledTypes`** + `recruitment-flow.tsx:413` から既存種別を渡す + `addStep` のクライアント側ガード + stories/テスト | 中 | 1 |

### フェーズ 2: 恒久対応 — スキーマとサーバー（#2027 非依存）

| PR | リポジトリ | 内容 | リスク | 依存 |
|---|---|---|---|---|
| **3** | wing-frontend | **N1 migration**（`job_route_url_id` 追加 + FK + index 群 + backfill）+ `schema.prisma`（§3.1）+ seed の `upsert` 修正（§4.5） | 低 | — |
| **4** | wing | **schema 同期**（`npm run db:setup` の差分コミット） | 低 | 3 |
| **5** | wing | **config API を行単位対応へ**: `getInterviewConfig` / `updateInterviewConfigTitle` / `createInterviewSection`（`interview-config.server.ts`）と 4 つの route に `jobRouteUrlId` オプションを追加。`findUnique` → `findFirst` + 決定的 `orderBy`。**フォールバック（指定なし = 募集単位の代表 1 件）を残す**ので既存呼び出しは無変更で動く | 中 | 4 |
| **6** | wing | **`@member-10` 撤廃に備えた既存箇所の修正**: `jobs/[jobCode]/route.ts:332/:363/:364` の配列化対応（`updateMany`）+ `duplicate/route.ts:21/:93/:98` の全 config ループ化 + **section のコピー漏れ修正**（§4.2） | 中 | 5 |
| **7** | wing-ai-backend | **モデル宣言の修正**（`unique=True` 撤去 / `uselist=False` 撤去 / `job_route_url_id` 追加）+ **設定解決を config id 直引きへ**（§5.5）+ テスト | 中 | 3 |

### フェーズ 3: URL とステップ識別（#2027 依存）

| PR | リポジトリ | 内容 | リスク | 依存 |
|---|---|---|---|---|
| **8** | wing-frontend | **AI 面接 3 行の動的セグメントページ追加**（`interview-setup/enter-name/[stepId]` / `interview-setup/camera-check/[stepId]` / `v2/interview/custom/[company]/step/[stepId]`）。中身は旧ページと同一実装（この時点では config を引き分けない）。**旧静的ページは残す**（§3.4）。**`mobile-redirect.ts:6-17` の `EXCLUDED_PATHS` 照合を前方一致へ**（§2.4.1） | 低（新規ファイル中心。middleware は 1 行） | #2027 PR 3 |
| **9** | wing | **`buildNewStepUrls` の AI 面接 3 行に `{step_access_uid}` を付与**（#2027 PR 6 の `FLOW_STEP_URL_TEMPLATES` 一元化に相乗り）+ `buildInitialRouteUrlRows`（`job-route-urls.server.ts:323-353`）も同時に | 中 | #2027 PR 6, 8 |
| **10** | wing | **企業側 UI を行単位 config へ**（`RecruitmentFlowContent` → `AiInterviewContent` に `jobRouteUrlId` を渡す・`use-interview-config.hook.ts` を `?jobRouteUrlId=` へ）+ §7 のガード撤去 | **高** | #2027 PR 7, 5 |
| **11** | wing-frontend | **URL 書き換え migration**（#2027 PR 9 の M2 に `aiInterview` の 3 行を含める） | 中（応募者の URL が実際に変わる） | 8, 9 |
| **12** | wing-frontend | **応募者側の config 解決を切替**（`[stepId]` → 行 → 代表行 → config。セッションへの config 紐付け）+ ai-backend への受け渡し | **高** | 11, 7 |
| **13** | wing-frontend | **N2 migration**（`jobId` / `jobCode` の unique 撤廃）+ wing への schema 同期 | 中（不可逆） | 10, 12 |

マージ順序: `1 → 2`（独立して先行）/ `3 → 4 → 5 → 6`、`3 → 7`（並行可）/
`8 → 9 → 10 → 11 → 12 → 13`。

### 検証方法

| PR | 検証 |
|---|---|
| 1, 2 | AI 面接ステップがある募集で「ステップを追加」に AI 面接が出ないこと。API を直叩きして 409 になること。**削除して 0 個にすると再び追加できること** |
| 3 | §6.1 の検証クエリ 3 本（ローカル期待値: 紐付き 2 / NULL 26 / 重複 0） |
| 5 | 既存の呼び出し（旧アジェンダ画面 + 採用フローの AI 面接ステップ）が従来どおり動くこと |
| 6 | 募集削除で全 config が論理削除されること。**募集複製でアジェンダ項目までコピーされること**（現状のバグ修正の受け入れ条件） |
| 7 | ai-backend のテストで、同一 job に config が 2 件ある状態でも指定した config が使われること |
| 8 | 動的セグメント URL に直接アクセスして旧ページと同じ描画になること。**`camera-check/mobile` が従来どおり解決されること**。**スマートフォン UA で `/interview-setup/enter-name/{uid}` が mobile-info に飛ばされないこと**（§2.4.1） |
| 11, 12 | ステージングで `aiInterview × 2` のフローを作り、応募者として 1 つ目 → 2 つ目 → リロード → ブラウザバック → URL 直打ちを確認。**別募集の uid を貼っても 404 になること** |
| 10 | company-web の E2E（`src/e2e/specs/recruitment-flow/`）に「AI 面接ステップを 2 つ作り、片方のアジェンダを編集してもう片方が変わらない」spec を追加。**これが本 issue の受け入れ条件** |
| 13 | 撤廃前に §5.2 の重複確認クエリ 2 本 |

**注意**: company-web の CI 実効ゲートは lint / format:check のみで、tsc・vitest は main 時点で
既存 failure がある。PR 6・10 のような広範な変更は**ローカルで tsc / vitest を回し、
既存 failure との差分**を確認する。

---

## 10. 未決事項（人間の判断が要る論点）

1. **ai-backend にステップをどう伝えるか**（§5.5）。
   (a) `job_interview_config_id` を面接リクエストに載せる / (b) `job_route_url_id` を載せる /
   (c) 既存の `sections` に相乗りする。**(a) を推奨**するが、`InterviewSession` に
   `jobInterviewConfigId` 列を足すかどうかを含めて ai-backend 側と合意が要る。

2. **恒久解を案 A（config 行単位化）にするか、案 B（セクション部分集合）にするか**（§3.3）。
   案 B は ai-backend への波及が小さいが、ステップごとに `depthMin` / `depthMax` /
   `initialQuestion` を変えられない。**要件次第**。

3. **seed（`jobs.json`）で行単位 config を表現するか**（§4.5）。
   `prisma/types.ts:49` は `interviewConfig` が単数。配列にするか、
   seed は「募集単位（`jobRouteUrlId = NULL`）の config だけ作る」で割り切るか。

4. **付随バグを本対応に含めるか**:
   - `duplicate/route.ts:94-101` が `jobInterviewSections` をコピーしない（アジェンダ項目が消える）
   - `jobs/[jobCode]/route.ts:364` の `update`（複数 config を想定していない）
   §9 では PR 6 に含める前提で書いたが、別 issue に切る判断もありうる。

5. **採用フローの AI 面接ステップが `Job.interviewSetupUrl` を無視している件**（§1.4）。
   `buildNewStepUrls:170` が `/interview-setup/enter-name/` 固定なので、
   募集で「氏名＋学校名」を選んでもフローの AI 面接ステップは氏名のみ画面を指す。
   ローカルの AP 系 40 ステップは DB を直接書き換えて回避している。
   **URL テンプレートを一元化する #2027 PR 6 の前に方針を決める**必要がある。

6. **#2027 設計書 §1.5 の件数を訂正するか**（§1.6）。
   「同一募集内で同じ `flow_step_type` が 2 ステップ = 11 組」は `jobs.deleted` 未考慮で、
   **生存募集では全種別ゼロ**。#2027 のデータ移行の見積もりと優先度に影響する。

7. **`e2e-mix-add-*` を生成する E2E の扱い**（§6.2）。
   短期緩和策を入れると「AI 面接ステップを 2 つ追加する」E2E は失敗する。
   現行 `src/e2e/` には見当たらないので、既に削除済みなら対応不要。

8. **再受験導線（`camera-check` への直接遷移 52 箇所）を Route Plan に載せるか**（§2.5）。
   現状は管理外で、uid 化後もそのままにするのが現実的だが、
   「採用フローの途中から再受験した応募者がどのステップに戻るか」は仕様として決まっていない。

---

## 11. 未確認事項

本書を書く過程で**確認できなかった**もの。実装前に埋める必要がある。推測で埋めていない。

- **本番・staging の実データ。** §1.6 はすべてローカル DB（`localhost:5432/wing`）の SELECT 結果。
  §6.3 の 4 本のクエリを本番で流し、特に**①（生存募集の AI 面接ステップ重複）が 0 行であること**を
  確認するまで、§7.2 の「既存データの仕様判断は不要」という結論は確定できない。
- **`mobileInterviewRedirect`（`wing-frontend/src/middleware.ts:25`）の挙動**。
  `/v2/interview/*` を書き換える middleware だが、深さ 5 の新パス
  （`/v2/interview/custom/[company]/step/[stepId]`）をどう扱うか未読・未検証。
- **`ENABLE_SMARTPHONE_SUPPORT` の各環境での値**（§2.4.1）。
  `true` なら `mobileRedirect` は `mobile-redirect.ts:22-25` で素通りするため
  `EXCLUDED_PATHS` の問題は顕在化しない。ローカル `.env:29` は `true` だが、
  dev / staging / 本番は Cloud Build の置換変数（`cloudbuild/web.yaml:83, :147` の
  `_ENABLE_SMARTPHONE_SUPPORT`）で決まり、値は未確認。**`false` の環境があれば §2.4.1 は実害になる。**
- **Next.js App Router で `/v2/interview/custom/[company]/step/[stepId]` と
  `/v2/interview/custom/[company]/[sessionId]` が共存できること**（§2.3）。
  セグメント数が違うので仕様上は共存するはずだが、本プロジェクトの Next.js バージョンでの
  実挙動は未検証。同様に `/interview-setup/camera-check/[stepId]` と
  `/interview-setup/camera-check/mobile/` の共存も未検証。
- **`/interview-setup/enter-name/[stepId]` を追加したときの `interviewSetupRedirect` の実挙動**（§2.4）。
  コード上は「middleware が発火しなくなり、marker 機構が不要になる」と読めるが、実機未確認。
  ログイン callback（`callbackUrl` に `NEXT_PUBLIC_ENTRY_URL` が入る経路）との組み合わせも未確認。
- **`wing-ai-backend` のマイグレーション体制**。alembic 等のディレクトリが見当たらず、
  DDL は wing-frontend の Prisma migration が単独で持っている前提に見えるが、
  ai-backend 側でスキーマを適用する仕組みがあるかは未確認。
- **`InterviewRequestModel.sections`（`app/api/v1/interview_response.py:62-63`）の値の形式**。
  セクションの `code` か `name` か、`InterviewSectionMaster` のどのカラムと突き合わせるかは未追跡。
  案 B（§3.3）を採るなら確定が要る。
- **`custom` シーンで `requested_sections` が常に空であること**。
  `/v2/interview/selected/*` からしか `?sections=` が渡らないというコード読解による結論で、
  他に `sections` を積む経路が無いかは全経路未追跡。
- **`interviewScene` / `Job.interviewUrl` と AI 面接ステップの関係**。
  `job_route_urls` の 3 行目は `buildNewStepUrls` が `/v2/interview/custom/{companyCode}` を
  直書きしており `Job.interviewUrl` を参照していないが、応募者側で `Job.interviewUrl` が
  どこで効くか（`src/hooks/use-interview-config.ts` 経由の別系統に見える）は未追跡。
  AI 面接ステップを 2 つ置いたとき、この募集単位設定をどう扱うかは未整理。
- **`job_route_url_masters` 経由のフロー**。ローカルは **0 行**なので実運用状況は判断できない
  （#2027 設計書 §10-4 の未決事項がそのまま残る）。master 行は募集横断のため
  `step_access_uid` を持てず、master 経由の募集では AI 面接ステップの一意化ができない。
- **`e2e-mix-add-*` / `e2e-dup-*` を生成した E2E spec の所在**（§6.2・§10-7）。
  現行 `src/e2e/` に該当文字列が無く、削除済みか別ブランチかを特定できていない。
