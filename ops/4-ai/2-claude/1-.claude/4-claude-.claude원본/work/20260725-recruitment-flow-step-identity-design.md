# 採用フロー「ステップ同一性」設計（2026-07-25）

対象 issue: [#2027](https://github.com/jsontyper/wing/issues/2027)（親 [#1648](https://github.com/jsontyper/wing/issues/1648)）
関連: [#2028](https://github.com/jsontyper/wing/issues/2028)（応募者が2つ目のステップに到達できない）/
[#2031](https://github.com/jsontyper/wing/issues/2031)（Route Plan の鮮度・プレースホルダー解決失敗）/
[#2035](https://github.com/jsontyper/wing/issues/2035)（公開セミナー未紐付けの公開ブロック）

**本書は設計方針であり、コードは 1 行も変更していない。** 実装着手前に §10 の未決事項の合意が要る。

解くべき問題を 1 行で言うと:

> **採用フローの「ステップ」に、`job_route_urls` の行 → 応募者側 URL → ステップの中身（config）を
> 貫く同一性が存在しない。** 現状の同一性は「募集 × ステップ種別」で、同じ種別を 2 つ置いた瞬間に破綻する。

リポジトリ表記:

- `company-web` = `wing/services/company-web`（企業管理画面）— 本書のパスは特記なき限りこのリポジトリの相対パス
- `wing-frontend` = 応募者向けサービス。**Prisma schema の真実源**（`.claude/skills/schema-sync`）

---

## 0. 決定事項

| 日付 | 決定 | 内容 |
|---|---|---|
| 2026-07-25 | **URL 形式は案D（不透明な識別子カラム）を採用** | `JobRouteUrl` に `stepAccessUid` を新設し、応募者に見える URL は `/chat-interview/{step_access_uid}` の形にする。**`job_route_urls.id`（全社横断の連番 BigInt）は URL に露出させない。** 詳細は §2・§3 |
| 2026-07-25 | **採番は DB デフォルト（`gen_random_uuid()`）** | `@default(dbgenerated("gen_random_uuid()"))`。既存 2558 行は `ADD COLUMN … DEFAULT` の 1 文で埋まり、書き込み経路 4 箇所（§4）はすべて無変更で済む。`SeminarInfo.seminarAccessUid` の id 依存ハッシュ方式（`src/libs/seminars.server.ts:248-250`）は**踏襲しない** |
| 2026-07-25 | **URL は「プレースホルダーをそのまま保存し、応募開始時にサーバー解決」（D-1）** | `job_route_urls.url` には `/chat-interview/{step_access_uid}` というリテラルを保存する。insert 時に実 uid を埋める案（D-2）は不採用。理由は §2・§4 |
| 2026-07-25 | **スコープは chat / form / personalInfo / entryMovie の 4 種別** | `movieSeminar`（`SeminarInfo.jobRouteUrlId`）と `aiInterview`（`JobInterviewConfig` の複数化）は**別 issue に切り出す**。切り出す内容は §8-1・§8-3 |

**§4（URL 生成責任の置き場所）の結論は初版から変わらない**: クライアント（`buildNewStepUrls`）に残す。
D-1 を選んだことでサーバーへ寄せる必要が消えたため（D-2 なら寄せる必要があった）。

---

## 1. 現状の整理

### 1.1 同一性の連鎖と、切れている箇所

```
[企業側] ステップ UI（左カラム）
    id = `step-${flowStep}`           ← 並び順由来の合成値（行 id ではない）
        src/libs/recruitment-flow.server.ts:34-35
        ※ select に id すら含まれない（:51-57）
          ↓  ①切れている: 右カラムへ「どのステップか」が渡らない
[企業側] ステップの中身（右カラム）
    種別だけで dispatch（type / title のみ）
        src/components/features/agenda/recruitment-flow/recruitment-flow-content.tsx:25-42
          ↓
[企業側] 中身の保存先
    JobEntryMovieConfig を (jobId, flowStepType) で 1 件に固定
        prisma/schema.prisma:1086 / src/libs/job-entry-movie-configs.server.ts:1031-1032
          ↓  ②切れている: 行と config の対応が無い
[DB]    job_route_urls 行（= 応募者導線の 1 URL）
    url は flowStepType だけから決まる
        src/components/contents/recruitment-flow/hooks/use-recruitment-flow-step.hook.ts:167-181
          ↓  ③切れている: 同種ステップは必ず同じ URL
[応募者] Route Plan の現在位置特定
    routes.findIndex(url 一致) = 先頭一致
        wing-frontend/src/libs/route-plan-url-sync.ts:41
          ↓  ④切れている: 2つ目に到達できない
[応募者] ステップの中身の取得
    jobId + flowStepType 直書きで config を引く
        wing-frontend/src/app/(entry)/chat-interview/page.tsx:60-63
        wing-frontend/src/app/(entry)/entry-movie/page.tsx:37-40
```

①〜④は独立したバグではなく、**「ステップの同一性が `job_route_urls` の行として流れていない」という 1 つの原因**の
別々の現れ方である。したがって `JobEntryMovieConfig.jobRouteUrlId` を足すだけでは②しか直らず、
③④が残るため応募者側は 2 つ目のステップに到達できないまま（#2028 の指摘どおり）。

### 1.2 company-web 側の該当箇所

| # | 箇所 | 現状 | 問題 |
|---|---|---|---|
| 1 | `src/components/contents/recruitment-flow/hooks/use-recruitment-flow-step.hook.ts:167-181` `buildNewStepUrls` | URL を `flowStepType` だけから決める | 同種ステップは必ず同一 URL |
| 2 | 同 `:138-158` `ensureFlowStepConfig` | `?flowStepType=X` で GET し、既存があれば `:148` で `return` | 2 つ目の config を作らない |
| 3 | 同 `:363-367` | テンプレート作成時、種別を `new Set` で重複排除してから config を用意 | `form × 2` テンプレートで config を 1 つしか作らない（現状は意図的だが行単位化後は撤廃対象） |
| 4 | `src/libs/job-entry-movie-configs.server.ts:1031-1032` `getJobEntryMovieConfig` | `findFirst({ jobId, flowStepType })` | どちらのステップを選んでも同じ config |
| 5 | 同 `:1829-1898` `createEntryMovieConfig` | `@@unique([jobId, flowStepType])` 違反を `:1896` で 409 | 2 つ目の config を作れない（**スキーマ変更が必須**） |
| 6 | 同 `:588-605` `findJobEntryMovieConfig` | `flowStepType` で絞らず `findFirst`（`orderBy` 無し = 非決定） | PATCH（`:1662`）/ PUT（`:1713`）/ DELETE（`:1943`）が別種別の config に誤着弾しうる |
| 7 | 同 `:1909-1935` `softDeleteEntryMovieAssetsByJobId` | `findFirst` で 1 件だけ論理削除 | 募集削除時に config が消え残る |
| 8 | `src/libs/job-route-urls.server.ts:509-529` `deleteJobRouteUrl` | 行のみ論理削除 | config が孤児として残る（§1.5 で実データ確認） |
| 9 | `src/app/api/companies/[companyCode]/jobs/[jobCode]/duplicate/route.ts:104-129` | `job_route_urls` の行だけコピー | 複製先はステップだけあって中身が空 |
| 10 | `src/libs/recruitment-flow.server.ts:34-35` / `:51-57` | ステップ id が `step-${flowStep}`、`select` に `id` 無し | 行の同一性が UI まで到達しない |
| 11 | `src/components/contents/recruitment-flow/recruitment-flow.tsx:42-51` | `parseFlowStep` / `shiftFlowStepId` で id を並び順から再計算 | 行 id ベースへ移すと add/delete/swap のローカル state 再計算（`:120-143`, `:159-195`, `:197-237`, `:267-299`）が全部影響を受ける |
| 12 | `src/components/features/agenda/recruitment-flow/recruitment-flow-content.tsx:25-42` | `type` / `title` しか受け取らない | 中身コンポーネントがステップを特定できない |
| 13 | `src/types/recruitment-flow.ts:115-124` | 録画選考テンプレートが `form × 2`（`:121-122`） | **テンプレートから同一 URL 2 本のフローが普通に作られる**（仮説でなく出荷済み） |

### 1.3 wing-frontend（応募者）側の該当箇所

| # | 箇所 | 現状 | 問題 |
|---|---|---|---|
| 14 | `src/libs/route-plan-url-sync.ts:41` | `routes.findIndex((r) => normalize(r.url) === currentPath)` | 同一 URL の 2 つ目に到達できず `:47-54` で `sync-backward`（#2028） |
| 15 | `src/libs/route-urls-extension.ts:68-81` | `job_route_urls` の select に行の識別子が無い | ステップ同一性が応募者側へ渡らない |
| 16 | 同 `:39-58` `resolveServerSidePlaceholders` | `{seminar_access_uid}` を行ごとに `map` で置換（`:54-57`） | **行単位のサーバー解決機構が既にある**（本設計で再利用する） |
| 17 | 同 `:84` | プレースホルダー解決失敗で `{ routeControlEnabled: false }` | フロー制御が丸ごと死ぬ（#2031 / #2035）。**新プレースホルダーがこの経路に乗らないことが実装上の必須条件**（§7-5） |
| 18 | `src/app/(entry)/chat-interview/page.tsx:60-63` | `getEntryMovieQuestions(jobId, { flowStepType: 'chat' })` | ステップではなく募集×種別で設問を引く |
| 19 | `src/app/(entry)/entry-movie/page.tsx:37-40` | 同上（`flowStepType: 'form'`） | 同上。コメント `:20` に「order6=form は seed で確定」と、**単一ステップ前提が明記されている** |
| 20 | `src/app/(entry)/personal-info/page.tsx:31` | `getPersonalInfoForm(userId, jobId)` | 種別すら見ておらず募集単位 |
| 21 | `src/libs/entry-movie-question.server.ts:109-117` | `config: { jobId, flowStepType }` で設問を絞る | 行単位化後は `jobRouteUrlId` での絞り込みが要る |
| 22 | `src/app/providers/route-plan-provider.tsx:214-215` | `readFromStorage()` のみで hydrate | 企業側の変更に追従しない（#2031-2） |
| 23 | `src/types/route-control.ts:1-9` `RouteUrlEntry` | `order / url / flowStep / flowStepType / stepTitle / …` | **案D では変更不要**（識別子は URL 自体が運ぶ。§3） |
| 24 | `src/middleware.ts:97-115` `matcher` | `/chat-interview` `/entry-movie` `/personal-info` は**対象外**。`/movie-seminar/:path*`（`:118`）`/interview-setup/(.*)`（`:103`）は対象 | 前者は動的セグメント追加が容易。後者は middleware 影響あり |

### 1.4 関係テーブルのスコープ一覧

| テーブル | 一意制約 | 実質スコープ | 同種ステップ複数化 |
|---|---|---|---|
| `JobRouteUrl`（`prisma/schema.prisma:189-212`） | `@@unique([jobId, order])`（`:208`） | **行単位**（唯一の行単位 id を持つ） | 可（既に複数行を作れる） |
| `JobEntryMovieConfig`（`:1051-1090`） | `@@unique([jobId, flowStepType])`（`:1086`）/ `entryCode @member-10`（`:1055`） | 募集 × 種別 | **不可**（本 issue の直接原因） |
| `EntryMovieQuestion`（`:1110-1143`） | なし（`jobEntryMovieConfigId` FK） | config 単位 | config が分かれれば自動的に分かれる。**`flowStepType` カラムは存在しない**（API 応答の値は config からのコピー: `src/libs/job-entry-movie-configs.server.ts:1110-1111`） |
| `JobApplicantAdditionalInfoConfig`（`:1025-1049`） | なし（`@@index([jobId])` のみ `:1044`） | **募集単位** | 不可（項目実体が job 単位。§8-2） |
| `SeminarInfo`（`:822-846`） | `seminarAccessUid @member-10`（`:826`）。`jobId` は index のみ（`:844`） | 暗黙に「1 募集 = 1 セミナー」だが **DB 制約なし** | 制約上は可だが取得側が非決定（§8-3） |
| `JobInterviewConfig`（`:762-781`） | **`jobId @member-10`（`:764`）/ `jobCode @member-10`（`:765`）** | 募集単位（構造上 1 件） | **不可**（`jobRouteUrlId` 追加では解けない。§8-1） |

### 1.5 ローカル DB で確認した実データ（2026-07-25 時点）

`postgresql://localhost:5432/wing`（**SELECT のみ実行。書き込みはしていない**）。
**本番・staging のデータは未確認**（§11）。

- PostgreSQL 14.18。`gen_random_uuid()` は `pg_catalog` に存在し `provolatile = 'v'`（volatile）
- `job_route_urls` 全 2558 行（論理削除含む）
- 同一募集内で **同じ `flow_step_type` が 2 ステップ**にある募集: 11 組
  （`chat×2`: 2 募集 / `aiInterview×2`: 3 募集 / `form×2`・`movieSeminar×2`・`personalInfo×2`: 各 2 募集）
- 同一募集内で **同じ `url` を持つ行**: 17 組（`/chat-interview/`・`/personal-info/`・`/entry-movie/`・
  `/movie-seminar/{seminar_access_uid}/1`・`/interview-setup/enter-name/`・`/v2/interview/custom/jsontyper` 等）
- 未削除 config 72 件。うち **10 件は同一 `flow_step_type` の `job_route_urls` 行が存在しない孤児**
  （#8 の `deleteJobRouteUrl` が config を残すため）
- `flow_step_type IS NULL` の config 5 件は全て録画選考テンプレート募集（`__entry_movie_tmpl_*`）。
  Postgres の unique は NULL 同士を衝突させないため、`@@unique([jobId, flowStepType])` 下でも共存している
- `flow_step_type` を持つ `job_route_urls` 行 223 件のうち 159 件は対応 config なし（config は遅延作成のため正常）
- 同一 job に複数セミナーが実在（`1d27e2e8…` = 3 件 / `bf9f1b94…` = 2 件）
- **issue 本文の再現データは既に変化している**: `job_route_urls` id 1791（flowStep 3 / chat）は
  `deleted = true` になっており、現在この募集のフローは 2 ステップ（1789 chat / 1790 movieSeminar）。
  一方 config は 8(chat) / 9(form) / 10(personalInfo) の 3 件が残り、**9・10 は孤児**

**移行設計上の含意**: `JobEntryMovieConfig.jobRouteUrlId` を **NOT NULL にはできない**（孤児 config が既に存在する）。
また `flow_step_type IS NULL` の config も残るため、backfill は「紐付かないものは NULL のまま残す」設計にする。

---

## 2. URL 形式の選択肢と比較

前提: **`decideUrlSyncAction` は pathname のみで照合する**（`wing-frontend/src/libs/route-plan-url-sync.ts:40-41`）。
したがって **クエリパラメータでの識別は Route Plan の照合に効かない**。パスに載せるか、照合方式を変えるかの二択になる。

### 案A: 行 id をパスに載せる — `/chat-interview/{jobRouteUrlId}`

行 id は作成後にしか確定しないため、「誰がいつ URL を確定させるか」で 3 つのサブ案に分かれる。

- **A-1: クライアントが作成後に URL を PATCH で書き戻す** — 往復が 1 回増え、中断すると URL が不完全な行が残る。
  URL 生成規則がクライアント・seed・複製・初期フローで二重定義になる
- **A-2: サーバー（`POST /job-route-urls`）が URL を生成する** — 行単位 API の設計方針
  （`src/types/job-route-url.ts:1-3`）と衝突し、`create` 後に自分の id で `update` する 2 段書き込みが要る
- **A-3: `{route_url_id}` プレースホルダーを保存し、応募開始時にサーバー解決する** — 機構としては最も素直

**案A は全サブ案とも不採用。理由は「`job_route_urls.id` の露出」**。
`id` は `BigInt @default(autoincrement())`（`prisma/schema.prisma:190`）で**全社横断の連番**のため、
応募者に見える URL に出すと他社を含む行数の推測材料になる。
機構面（A-3）は優れているので、**案D はその機構をそのまま流用し、載せる値だけを不透明な uid に差し替える**。

### 案B: 並び順由来の番号 — `/chat-interview/{flowStep}`

- 長所: 作成時に確定する。seed に直書きできる。URL が「2 番目のステップ」と読めて意味的に自然
- 短所: **`flowStep` は並び替え・削除で変わる**。
  `swapSteps`（`use-recruitment-flow-step.hook.ts:211-236`）は `flowStep` をグループ間で交換し、
  `deleteStep`（`:241-269`）は後続の `flowStep` を 1 ずつ詰める。そのたびに URL 書き換えが必要になり、
  **書き換え漏れ = 応募者側の即死**。さらに進行中の応募者の Route Plan（sessionStorage）は旧 URL のままなので、
  企業が並び替えた瞬間に既存応募者の導線が壊れる
- 評価: 並び替え耐性が致命的に欠ける。**不採用**

### 案C: URL は変えず、別の手段でステップを特定する

`currentIndex` 近傍探索で `decideUrlSyncAction` の一致判定を変える。
jsontyper/wing-frontend#5022 として一度実装され、#2028 のコメントで close 済み。

- 長所: DB 変更ゼロ・URL 変更ゼロ・移行不要。**#2028 の巻き戻りだけは止まる**
- 短所: **URL 直打ち・ブラウザバック・リロード後の初回照合で「どちらのステップか」が決まらない**。
  企業側の config 分離（本 issue の本題）は**まったく解決しない**。
  `redirect-not-found`（`route-plan-url-sync.ts:70`）の誤発火リスクも増える
- 評価: **対症療法。単独では不採用**。移行期間中の保険としてのみ検討余地あり（§7-4）

### 案D ★採用: 不透明な識別子カラムを新設 — `/chat-interview/{stepAccessUid}`

`JobRouteUrl` に `stepAccessUid`（不透明な一意文字列）を追加する。
案A-3 の解決機構をそのまま使い、載せる値を連番 id から不透明 uid に差し替えたもの。

**採番は insert 時点で確定できる**（行 id と違い、値が id に依存しないため）。
これにより「行 id は作成後にしか確定しない」という案A の出発点だった制約が消え、
URL の持ち方に 2 つの選択肢が生まれる。

#### D-1 ★: プレースホルダーを保存し、応募開始時にサーバー解決する

`job_route_urls.url` に `/chat-interview/{step_access_uid}` という**リテラル**を保存する。
`resolveServerSidePlaceholders`（`wing-frontend/src/libs/route-urls-extension.ts:39-58`）が
`{seminar_access_uid}` と同じ機構で、**その行自身の `stepAccessUid`** に置換して Route Plan に載せる。

- 長所:
  - **`job_route_urls` の書き込み経路 4 箇所（§4）がすべて無変更で済む**
  - **募集複製が自動的に正しくなる**。`duplicate/route.ts:121-128` は url をそのままコピーするので、
    複製先の行は自分の uid で解決される
  - **seed が無変更で済む**。`jobs.json` にリテラルのプレースホルダーを書けばよい
  - 既存データ移行が **URL 末尾へのプレースホルダー付与 1 本の `UPDATE`**
  - **内部の BigInt `id` がサーバーの外に一切出ない**（`RouteUrlEntry` への型追加すら不要）
- 短所:
  - 保存された `url` はそれ単体では動く URL ではない（`{seminar_access_uid}` と同じ性質）
  - `job_route_url_masters`（`prisma/schema.prisma:214-227`）は募集横断の共有行で uid を持てないため、
    master 経路（`route-urls-extension.ts:92-101`）ではこのプレースホルダーを使えない（§10-4）
  - 解決漏れが client に届くと `resolveRouteUrlPlaceholders`（`wing-frontend/src/utils/route-urls.ts:19-33`）が
    `unresolvedKeys` を返して遷移が止まる → **サーバー側で必ず解決される実装・テストが必須**（§7-5）

#### D-2: insert 時に実 uid を URL に埋める

`stepAccessUid` を採番したうえで、同じ insert で `url = '/chat-interview/' + uid` を書き込む。

- 長所: 保存された `url` がそのまま動く URL になり、解決ステップへの依存が無い
- 短所:
  - **`job_route_urls` への書き込み経路 4 箇所すべてに uid 採番 + URL 組み立てを実装する必要がある**
    （§4 の表）。§4 の結論（URL 生成はクライアントに残す）が覆り、サーバーへ寄せる改修が要る
  - **募集複製が壊れる**。`duplicate/route.ts:121-128` が url をそのままコピーすると、
    複製先の行の url は**コピー元の uid** を指す。応募者側の照合（`step_access_uid` × セッションの `job_id`）に
    引っかからず 404 になる。複製側で uid 再採番 + URL 再構築が必須
  - **seed が扱いにくい**。`jobs.json` に uid を直書きすると dev / prod で同じ値になり `@member-10` に衝突しうる。
    seed 側にも採番ロジックが要る
  - DB デフォルト採番（`gen_random_uuid()`）と併用できない。
    「DB が採番した値」を同じ insert の別カラムに埋め込めないため、アプリ側採番（`crypto.randomUUID()`）に固定される
- 評価: **不採用**。「insert 時に確定できる」という案D の利点は、D-1 で
  **DB デフォルト採番を使えるようにする**形で回収したほうが、変更点が圧倒的に少ない

### 比較まとめ

| | A-1 | A-2 | A-3 | B | C | **D-1 ★** | D-2 |
|---|---|---|---|---|---|---|---|
| 並び替え耐性 | ○ | ○ | ○ | ✗ | △ | **○** | ○ |
| 既存データ移行のしやすさ | ○ | ○ | ○ | ○ | ◎（不要） | **○** | △ |
| リロード / 戻る / 直打ち | ○ | ○ | ○ | ○ | ✗ | **○** | ○ |
| URL 生成責任の一元化 | ✗ | △ | ○ | ○ | — | **○（変更不要）** | △（サーバーへ移動） |
| 書き込み経路の改修（4 箇所） | 1 箇所 +PATCH | 1 箇所 | **0 箇所** | 4 箇所 | 0 箇所 | **0 箇所** | 4 箇所 |
| 募集複製の正しさ | ○ | ○ | ○ | 要修正 | ○ | **○（自動）** | ✗（要修正） |
| 応募者に見える URL の妥当性 | ✗ 連番露出 | ✗ 連番露出 | ✗ 連番露出 | ○ | ◎（不変） | **○ 不透明** | ○ 不透明 |
| 企業側 config 分離を解けるか | ○ | ○ | ○ | ○ | ✗ | **○** | ○ |
| 実装量 | 中 | 中〜大 | 中 | 中 | 小 | **中** | 大 |

---

## 3. 推奨案

### **案D-1 を採用する。**

1. `JobRouteUrl` に `stepAccessUid`（`uuid` 型・`@member-10`・**DB デフォルト `gen_random_uuid()`**）を追加する。
2. `job_route_urls.url` には `/chat-interview/{step_access_uid}` というリテラルを保存する。
3. 応募開始時に `resolveServerSidePlaceholders`（`wing-frontend/src/libs/route-urls-extension.ts:39-58`）が
   **その行自身の `stepAccessUid`** に置換して Route Plan に載せる。
4. 応募者側は `/chat-interview/[stepId]/page.tsx` で uid を受け取り、
   **`step_access_uid` × セッションの `job_id`** で行を特定し、その行 id で config を引く。
5. `JobEntryMovieConfig.jobRouteUrlId` を追加して中身を行単位にする。

理由:

- **書き込み経路を 1 箇所も変えずに済む**（§4）。DB デフォルト採番により、
  company-web の 3 経路（`createJobRouteUrl` / `createInitialJobRouteUrls` / 募集複製）と
  wing-frontend の seed 3 経路のすべてが無変更で uid を得る。
- **募集複製が自動的に正しくなる**。D-2 だとここが壊れる（コピー元の uid を指してしまう）。
- **連番 id が外に出ない**。`RouteUrlEntry`（`wing-frontend/src/types/route-control.ts:1-9`）に
  内部 id を足す必要すらなく、サーバー境界の外に BigInt id が漏れない。
- **並び替えに強い**。`reorderJobRouteUrls`（`job-route-urls.server.ts:537-572`）は
  `order` / `flowStep` しか触らないので uid は不変。
- **既存機構の素直な拡張**。`{seminar_access_uid}` の解決は既に行ごとの `map`（`:54-57`）で動いている。
- `/chat-interview` `/entry-movie` `/personal-info` は middleware の matcher 対象外
  （`wing-frontend/src/middleware.ts:97-115`）なので、動的セグメント追加に middleware の追随が不要。
  既存の静的ページも残せるので後方互換を取りやすい（§7）。

適用範囲は **chat / form / personalInfo / entryMovie の 4 種別**（§0 の決定 4）。

### 3.1 採番方法の選択

| 方式 | 既存 2558 行 | 書き込み経路の改修 | 評価 |
|---|---|---|---|
| **`@default(dbgenerated("gen_random_uuid()"))` ★** | `ADD COLUMN … NOT NULL DEFAULT gen_random_uuid()` **1 文で全行に別々の値が入る**（volatile default のためテーブル書き換えが走り行ごとに評価される） | **0 箇所** | 採用 |
| Prisma `@default(uuid())`（クライアント側採番） | 自動では入らない。`prisma migrate dev` が出す `ADD COLUMN … NOT NULL`（デフォルト無し）は**非空テーブルで失敗**するため、どのみち手書き `UPDATE` が要る | 0 箇所（Prisma 経由のみ。raw SQL 経由の書き込みは uid を得られない） | 不採用 |
| `SeminarInfo` 方式（`createHash('sha256').update(SALT + companyCode + id)`。`src/libs/seminars.server.ts:248-250`） | 全行に対する UPDATE が要る | **4 箇所すべて**（id 依存のため insert 後に UPDATE が必要） | **踏襲しない** |

`SeminarInfo` 方式を踏襲しない理由:

- **chicken-and-egg が復活する**。実際の実装（`src/libs/seminars.server.ts:390-410`）は
  `seminarAccessUid: randomUUID(), // IDが確定するまでの一時値` で insert し、
  `:404-410` で id 確定後にハッシュを計算して UPDATE し直している。この 2 段書き込みを
  `job_route_urls` の全書き込み経路に持ち込む理由がない。
- **決定的ハッシュなので推測可能性がある**。salt が漏れれば `companyCode` + 連番 id から算出できる。
  「連番を露出しない」という今回の決定の趣旨に照らすと弱い。
- 64 hex 文字と長い。

**衝突可能性**: UUID v4 の衝突確率は無視できる。`@member-10` を付けるので、
万一衝突しても静かに誤ルーティングするのではなく insert が失敗する（fail loud）。

**型**: `@member-11Uuid`（Postgres ネイティブ `uuid`）を採用する。Prisma 上は `String` にマップされるので
アプリ側コードへの影響はない。既存 schema は id 列に `String @member-11VarChar(191)` を使っており
`@member-11Uuid` の前例は無いが、`gen_random_uuid()` の戻り値型と一致させるほうが素直
（`::text` にキャストして `VarChar(36)` に入れる選択肢もある。前例: `20250606232542_add_company_code_to_job/migration.sql:18`）。

---

## 4. URL 生成責任の置き場所

**結論: クライアント（`buildNewStepUrls`）に残す。サーバーへは寄せない。初版から変更なし。**

D-1 ではクライアントが書くのは `'/chat-interview/{step_access_uid}'` という**行に依存しないリテラル**で、
uid の解決は「読み取り時・応募開始時」の 1 箇所（`route-urls-extension.ts`）に集約される。
つまり **書き込み側は誰も uid を知らなくてよい**。

`job_route_urls` への書き込み経路は 4 系統あり、D-1 + DB デフォルト採番では**すべて無変更**で済む:

| # | 経路 | 箇所 | D-1 | D-2 なら |
|---|---|---|---|---|
| 1 | ステップ追加・テンプレート作成 | `src/libs/job-route-urls.server.ts:454`（`createJobRouteUrl`） | 無変更 | uid 採番 + URL 組み立て |
| 2 | 新規募集の初期フロー | 同 `:376`（`createInitialJobRouteUrls`） | 無変更 | 同上 |
| 3 | 募集複製 | `src/app/api/companies/[companyCode]/jobs/[jobCode]/duplicate/route.ts:121` | 無変更（url をコピーするだけで正しい） | **uid 再採番 + URL 再構築が必須**（怠るとコピー元を指す） |
| 4 | seed | `wing-frontend/prisma/seeds/{development,production}/seed-from-json.ts:97`、`prisma/seeds/production/company-job-data.ts:2165` | 無変更（JSON にリテラルを書くだけ） | 採番ロジックの追加 |

ただし **URL 規則の重複は解消しておく**べき。現在 URL リテラルは以下に散在している:

| 経路 | 箇所 |
|---|---|
| ステップ追加・テンプレート作成 | `src/components/contents/recruitment-flow/hooks/use-recruitment-flow-step.hook.ts:167-181` |
| 新規募集の初期フロー | `src/libs/job-route-urls.server.ts:311-364` |
| seed | `wing-frontend/prisma/seeds/{development,production}/data/jobs.json` |
| 応募者側の解決 | `wing-frontend/src/libs/route-urls-extension.ts:31`（`SEMINAR_ACCESS_UID_PLACEHOLDER`） |

`wing-1/CLAUDE.md` の「型・ロジック・定数を複数ファイルに重複定義しない」に従い、
**`src/types/recruitment-flow.ts` に `FLOW_STEP_URL_TEMPLATES: Record<FlowStepType, string[]>` を置き、
`buildNewStepUrls` と `buildInitialRouteUrlRows` の両方がそれを参照する**形にする（§9 の PR 6）。
プレースホルダー名（`{step_access_uid}`）はリポジトリを跨いで使う文字列だが**共有する仕組みが無い**ため、
双方に定数として定義し、名前をコメントで相互参照する。

---

## 5. スキーマ変更案

### 5.1 `prisma/schema.prisma` の差分（wing-frontend が真実源）

```prisma
model JobRouteUrl {
  id              BigInt    @id @default(autoincrement())
  // 応募者に見える URL に載せる不透明な識別子。連番 id を露出させないために設ける。
  // DB デフォルト採番なので、どの書き込み経路（アプリ / seed / raw SQL）でも必ず値が入る。
  stepAccessUid   String    @member-10 @default(dbgenerated("gen_random_uuid()")) @member-12("step_access_uid") @member-11Uuid
  // ...（他の既存フィールドは変更なし）
  job             Job       @member-13(fields: [jobId], references: [id])
  entryMovieConfig JobEntryMovieConfig?          // ← 追加（1 行 : 0..1 config）

  @@unique([jobId, order])
  @@index([jobId])
  @@index([companyId])
  @@map("job_route_urls")
}

model JobEntryMovieConfig {
  // ...
  jobRouteUrlId  BigInt?  @member-10 @member-12("job_route_url_id")   // ← 追加
  // ...
  job            Job           @member-13(fields: [jobId], references: [id])
  jobRouteUrl    JobRouteUrl?  @member-13(fields: [jobRouteUrlId], references: [id])  // ← 追加
  questions      EntryMovieQuestion[]
  questionGroups EntryMovieQuestionGroup[]

  // @@unique([jobId, flowStepType])   ← 撤廃（M3 で）
  @@index([jobId, flowStepType])       // ← 撤廃した unique の代わりにフォールバック GET 用の index を残す
  @@index([jobId])
  @@index([jobCode])
  @@map("job_entry_movie_configs")
}
```

設計上のポイント:

- **`stepAccessUid` は NOT NULL**。DB デフォルトで既存行も新規行も必ず埋まるため、nullable にする理由がない。
- **`jobRouteUrlId` は nullable のまま恒久的に維持する。** §1.5 のとおり孤児 config が既に 10 件あり、
  `flow_step_type IS NULL` のテンプレート config も 5 件ある。`NULL` の意味は
  「旧データ、または特定ステップに属さない募集単位の config」と定義する。
- **`jobRouteUrlId` は `@member-10`（単一カラム）にする。** Postgres は NULL 同士を衝突させないため、
  「1 行につき config は最大 1 件」を保証しつつ、NULL の孤児は複数残せる。
- **`@@unique([jobId, flowStepType])` の撤廃は最後**。撤廃した瞬間に旧コードの重複防止
  （`createEntryMovieConfig` が P2002 を 409 に変換: `src/libs/job-entry-movie-configs.server.ts:1893-1898`）が
  効かなくなるため、両アプリの切替が完了してからにする。

### 5.2 wing-frontend 側の migration 発行手順

`prisma/migrations/` の命名規則を実際に確認した結果:

- ディレクトリ名 = `<14 桁タイムスタンプ>_<snake_case の説明>` / 中身は `migration.sql` 1 本
- 例: `20260619110000_allow_multiple_entry_movie_configs_per_job`（`@@unique([jobId, flowStepType])` を作った migration）、
  `20260616232724_add_flow_step_to_route_urls`
- **`prisma migrate dev` が生成する秒精度のタイムスタンプと、手書きの `HHMM00` 形式が混在**している
  （`20260619090000_…` / `20260713000000_…` / `20260721170000_…`）。順序が保たれれば手書きでも問題ない
- `migration_lock.toml` の provider は `postgresql`
- **データ移行を `migration.sql` に直接書く前例がある**:
  `20260721170000_add_job_applicant_client_entry_id`（`ALTER TABLE` → コメント → `UPDATE`）、
  `20260701041950_uemaa_choice_to_selected_choice_ids`（`ADD COLUMN` → `UPDATE`（backfill）→ `DROP CONSTRAINT` → `DROP COLUMN`）
- **`gen_random_uuid()` を migration 内で使う前例がある**:
  `20250606232542_add_company_code_to_job/migration.sql:18`（`gen_random_uuid()::text`）

発行する migration は 4 本:

| | ディレクトリ名（案） | 内容 |
|---|---|---|
| M1a | `<ts>_add_step_access_uid_to_job_route_urls` | `step_access_uid` 追加（NOT NULL + DB デフォルト）+ unique index |
| M1b | `<ts>_add_job_route_url_id_to_entry_movie_config` | `job_route_url_id` 追加 + FK + unique index + `(job_id, flow_step_type)` index + backfill |
| M2 | `<ts>_add_step_access_uid_placeholder_to_route_urls` | 既存 URL へのプレースホルダー付与 |
| M3 | `<ts>_drop_entry_movie_config_job_id_flow_step_type_unique` | `@@unique([jobId, flowStepType])` 撤廃 |

手順（`wing-frontend/.claude/skills/prisma/SKILL.md` に準拠）:

```bash
# wing-frontend で
npx prisma migrate dev --name add_step_access_uid_to_job_route_urls
#   または .claude/skills/prisma/migrate.sh add_step_access_uid_to_job_route_urls
```

**生成された `migration.sql` は必ず手で確認・修正する**。特に M1a は、Prisma が
`@default(dbgenerated(...))` を正しく `DEFAULT gen_random_uuid()` として出力するかを確認し、
出力されなければ手で追記する（デフォルト無しの `ADD COLUMN … NOT NULL` は非空テーブルで失敗する）。
M1b の backfill `UPDATE`（§6.3）も手で追記する。

同 SKILL.md の「スキーマ変更時の包括チェックリスト」に従い、以下も確認する:

- [ ] `prisma/schema.prisma`
- [ ] `prisma/migrations/`
- [ ] development seed（`prisma/seeds/development/data/jobs.json`）— **URL に `{step_access_uid}` を付ける**
- [ ] production seed（`prisma/seeds/production/data/jobs.json`）— 同上
- [ ] seed 読み込み処理（`prisma/seeds/development/seed-from-json.ts:93-124` / `production/seed-from-json.ts:97` /
      `production/company-job-data.ts:2165`）— **`url` はそのまま渡り、uid は DB デフォルトで入るので変更不要**
- [ ] `prisma/types.ts:166-175`（`routeUrls` の型）— 変更不要
- [ ] `npx prisma generate`
- [ ] wing（company-web）へ schema 同期

### 5.3 company-web への同期手順

`wing-1/.claude/skills/schema-sync/SKILL.md` に準拠。**company-web で `prisma migrate` は使わない。**

```bash
# wing-frontend を main・pull 済みにしてから
cd wing-1/services/company-web
npm run db:setup           # wing-frontend から schema 同期 + prisma generate
git status
git diff services/company-web/prisma/schema.prisma
```

`db:setup` は共有フロントコンポーネント・アセットも同期するため、**schema 以外の想定外差分が
混ざっていないか**を確認してからコミットする。デプロイはコミット済みコピーを使うので、
wing 側にコミットするまで反映されない。

---

## 6. 既存データ移行 SQL の方針

### 6.1 段階

| フェーズ | 内容 | 旧コードでの安全性 |
|---|---|---|
| M1a | `job_route_urls.step_access_uid` 追加（NOT NULL + DB デフォルト）+ unique | 安全（旧コードは新カラムを見ない） |
| M1b | `job_entry_movie_configs.job_route_url_id` 追加（nullable）+ backfill | 安全（同上） |
| M2 | 既存 URL へのプレースホルダー付与 | **応募者側 UI 対応の後**（先に走らせると 404 になる） |
| M3 | `@@unique([jobId, flowStepType])` の撤廃 | **両アプリの切替完了後のみ** |

### 6.2 M1a: `step_access_uid` の追加

```sql
-- AlterTable: 応募者に見える URL に載せる不透明な識別子。
-- gen_random_uuid() は volatile のため、既存行にも行ごとに異なる値が入る（テーブル書き換えが走る）。
ALTER TABLE "job_route_urls"
  ADD COLUMN "step_access_uid" UUID NOT NULL DEFAULT gen_random_uuid();

-- CreateIndex
CREATE UNIQUE INDEX "job_route_urls_step_access_uid_key"
  ON "job_route_urls"("step_access_uid");
```

- **既存行の backfill は不要**。volatile デフォルト付きの `ADD COLUMN` はテーブル書き換えを伴い、
  行ごとにデフォルト式が評価される（ローカル DB で `gen_random_uuid()` の `provolatile = 'v'` を確認済み）。
  **この挙動自体は Postgres の仕様だが、書き込み権限が無いため本 DB では未検証**（§11）
- テーブル書き換えの間 `ACCESS EXCLUSIVE` ロックがかかる。ローカルは 2558 行なので一瞬。
  **本番の行数は未確認**（§11）
- ロールバック: `ALTER TABLE "job_route_urls" DROP COLUMN "step_access_uid";`（index も落ちる）

### 6.3 M1b: `job_route_url_id` の追加 + backfill

```sql
-- AlterTable
ALTER TABLE "job_entry_movie_configs" ADD COLUMN "job_route_url_id" BIGINT;

-- AddForeignKey
ALTER TABLE "job_entry_movie_configs"
  ADD CONSTRAINT "jemc_job_route_url_fkey"
  FOREIGN KEY ("job_route_url_id") REFERENCES "job_route_urls"("id")
  ON DELETE SET NULL ON UPDATE CASCADE;

-- CreateIndex（1 行 : 最大 1 config。NULL は複数許容される）
CREATE UNIQUE INDEX "job_entry_movie_configs_job_route_url_id_key"
  ON "job_entry_movie_configs"("job_route_url_id");

-- CreateIndex（撤廃予定の unique の代わりにフォールバック GET 用）
CREATE INDEX "job_entry_movie_configs_job_id_flow_step_type_idx"
  ON "job_entry_movie_configs"("job_id", "flow_step_type");

-- Backfill: 既存 config を同一 flow_step_type の最若ステップへ紐付ける。
-- 対応する行が無い config（募集削除・ステップ削除で孤児化したもの）は NULL のまま残す。
UPDATE "job_entry_movie_configs" c
SET "job_route_url_id" = r."id"
FROM (
  SELECT DISTINCT ON ("job_id", "flow_step_type") "id", "job_id", "flow_step_type"
  FROM "job_route_urls"
  WHERE "deleted" = false AND "flow_step_type" IS NOT NULL
  ORDER BY "job_id", "flow_step_type", "flow_step" NULLS LAST, "order", "id"
) r
WHERE c."deleted" = false
  AND c."flow_step_type" IS NOT NULL
  AND c."job_id" = r."job_id"
  AND c."flow_step_type" = r."flow_step_type";
```

- `DISTINCT ON` により「1 (job, type) につき行 1 件」が保証されるので、unique 制約に違反しない
- 既存 config は `@@unique([jobId, flowStepType])` により (job, type) あたり 1 件しかないので、
  逆向きの重複も起きない
- **2 つ目以降のステップは config を持たない状態で残る**。企業が開くと 404 → 新規作成される
  （`use-chat-questions.hook.ts:179-187` / `use-form-questions.hook.ts:194-` が 404 を空データとして扱い、
  保存時に POST する既存の挙動をそのまま使える）

ローカル DB で SELECT として実行した検証結果（**書き込みはしていない**）:

| 確認 | 結果 |
|---|---|
| 紐付く config 数 | 62 件（未削除 72 件 − `flow_step_type IS NULL` 5 件 − 孤児 5 件） |
| 紐付け先 `job_route_urls.id` の重複 | **0 件**（`job_route_url_id` の unique 制約に違反しない） |
| 紐付かず NULL のまま残る config | 10 件（§1.5 の孤児 + テンプレート） |

ロールバック: `ALTER TABLE "job_entry_movie_configs" DROP COLUMN "job_route_url_id";`。
**M1a / M1b はどちらも additive なので、コードを revert しても DB 側は放置して問題ない**
（`wing-1/.claude/skills/release-strategy` の「ロールバック計画」に一致）。

### 6.4 M2: URL のプレースホルダー付与

```sql
-- 既存の「セグメント無し」URL に {step_access_uid} を付与する。
-- 末尾スラッシュの有無を吸収してから付ける。
UPDATE "job_route_urls"
SET "url" = rtrim("url", '/') || '/{step_access_uid}'
WHERE "deleted" = false
  AND "flow_step_type" IN ('chat', 'form', 'personalInfo', 'entryMovie')
  AND "url" NOT LIKE '%{step_access_uid}%'
  AND rtrim("url", '/') IN ('/chat-interview', '/entry-movie', '/personal-info');
```

- `rtrim(url, '/')` で `/chat-interview/` と `/chat-interview` の両方を拾う
- **`url` が上記 3 パス以外の行（企業が独自 URL を入れた行・master 由来）は触らない**
- `job_route_url_masters` は対象外（uid を持てないため。§10-4）

ローカル DB での対象件数（SELECT で確認）: `/chat-interview` 92 行 / `/entry-movie` 73 行 / `/personal-info` 58 行 =
**223 行（= `flow_step_type` が chat / form / personalInfo の全行）**。
つまりローカルには「3 パス以外の URL を持つ config 系ステップ」は存在しない。**本番は未確認**（§11）。

ロールバック:

```sql
UPDATE "job_route_urls"
SET "url" = replace("url", '/{step_access_uid}', '/')
WHERE "url" LIKE '%/{step_access_uid}%';
```

### 6.5 M3: unique 撤廃

```sql
DROP INDEX "job_entry_movie_configs_job_id_flow_step_type_key";
```

これは**巻き戻しにくい**（撤廃後に重複 config が作られると unique を復活できない）。
実行前に「重複が無いこと」の確認クエリを用意しておく:

```sql
SELECT "job_id", "flow_step_type", count(*)
FROM "job_entry_movie_configs" WHERE "deleted" = false
GROUP BY 1, 2 HAVING count(*) > 1;
```

---

## 7. 後方互換

### 7.1 旧 URL で入ってくる応募者

進行中の Route Plan は **sessionStorage にしか無く、企業側の変更に追従しない**
（`wing-frontend/src/app/providers/route-plan-provider.tsx:214-215`。#2031-2 と同じ根）。
M2 の URL 書き換え時点で進行中の応募者は、旧 URL（`/chat-interview/`）を持ったままになる。

**対策: 旧静的ページを残す。**
`src/app/(entry)/chat-interview/page.tsx` を残したまま `src/app/(entry)/chat-interview/[stepId]/page.tsx` を
追加する（Next.js App Router では静的セグメントが動的セグメントより優先されるため共存可能。
`/chat-interview` 配下に他のサブルートは存在しないことを確認済み）。
旧ページは現行実装（`jobId + flowStepType` の代表 1 件）のまま維持する。

撤去タイミングは sessionStorage の寿命に依存するため厳密には決められない。
**最低 1 リリースサイクル、実務上は 1 か月程度残す**ことを提案する（§10-3）。

### 7.2 `?flowStepType=X` のみの GET を使っている既存箇所

company-web で `GET /job-entry-movie-configs?flowStepType=X` を呼んでいる非テストコードは **9 箇所**
（issue 本文の「6 hook」は読み取り側のみの概算と思われる）:

| # | 箇所 | 用途 | 行単位化後 |
|---|---|---|---|
| 1 | `src/components/contents/recruitment-flow/hooks/use-recruitment-flow-step.hook.ts:147` | ステップ追加時の config 事前作成 | **要変更**（行単位で作る） |
| 2 | `src/components/features/agenda/recruitment-flow-contents/chat-content/hooks/use-chat-questions.hook.ts:179` | チャット設問の編集 | **要変更**（`?jobRouteUrlId=` へ） |
| 3 | `.../form-content/hooks/use-form-questions.hook.ts:194` | フォーム設問の編集 | **要変更** |
| 4 | `.../personal-info-content/hooks/use-personal-info.hook.ts:118` | 応募者情報の編集 | **要変更** |
| 5 | `src/components/features/additional-info-group-section/hooks/use-get-additional-info-groups.hook.ts:171` | 応募者詳細（chat / form を両方引く） | フォールバックで維持 |
| 6 | `src/components/features/basic-info-section/hooks/use-get-basic-info.hook.ts:187` | 応募者詳細（同上） | フォールバックで維持 |
| 7 | `src/components/features/chat-answers-section/hooks/use-get-chat-answers.hook.ts:73` | 応募者詳細のチャット回答 | フォールバックで維持 |
| 8 | `src/components/features/form-answers-section/hooks/use-get-form-answers.hook.ts:83` | 応募者詳細のフォーム回答 | フォールバックで維持 |
| 9 | `src/components/features/session-detail-tabs/components/chat-log-tab/hooks/use-get-chat-log.hook.ts:94` | 面談ログのチャットログ | フォールバックで維持 |

**方針**: `getJobEntryMovieConfig`（`src/libs/job-entry-movie-configs.server.ts:1019-1044`）に
`jobRouteUrlId` オプションを追加し、優先順位を

1. `jobRouteUrlId` 指定 → その config（無ければ 404）
2. `flowStepType` のみ指定 → **その種別の代表 1 件**（`jobRouteUrlId` を持つもののうち最若 → 無ければ `NULL` のもの）

とする。**5〜9 は変更不要**になる（表示が「代表 1 件」になるのは現状と同じ挙動）。
ただし `findFirst` に `orderBy` が無いと非決定になる（§1.2 #6）ため、
**フォールバック側にも決定的な `orderBy` を必ず入れる**。

なお 5〜9 は「応募者 1 名の回答を設問と突き合わせる」用途なので、
本来は**回答が属する config を回答側から辿るべき**（`EntryMovieQuestion.jobEntryMovieConfigId` が既にある）。
これは本 issue のスコープ外だが、代表 1 件フォールバックが恒久解でないことは明記しておく（§10-2）。

### 7.3 進行中の Route Plan（sessionStorage）

**案D では `RouteUrlEntry`（`wing-frontend/src/types/route-control.ts:1-9`）の型変更が不要**。
識別子は解決済み URL そのものが運ぶため、Route Plan の形は変わらない。
旧 plan（旧 URL）でも `decideUrlSyncAction` は URL 照合で動くので、
§7.1 の旧ページが残っている限り壊れない。

### 7.4 移行期間中に壊れないための順序

```
1. M1a + M1b（step_access_uid 追加 / job_route_url_id 追加 + backfill）  … DB のみ。両アプリ無影響
2. wing-frontend: 動的セグメントページを追加                             … 新規ファイルのみ。旧ページは残す
   /chat-interview/[stepId] · /entry-movie/[stepId] · /personal-info/[stepId]
   route-urls-extension に {step_access_uid} 解決を追加
3. company-web: config API に jobRouteUrlId を追加                        … 追加のみ。既存 ?flowStepType= は動く
4. company-web: 編集 UI を行単位へ切替                                    … 既存変更（QA 必須）
   buildNewStepUrls に {step_access_uid} を付与
   ステップ id を step-${flowStep} → 行 id へ
5. M2（既存 URL の書き換え）                                              … ここで初めて応募者の URL が変わる
6. wing-frontend: 応募者側ページを jobRouteUrlId で config 取得へ切替
7. M3（unique 撤廃）                                                      … 全切替の確認後
8. 旧静的ページの撤去                                                      … 1 か月後めど
```

- **2 を 5 より先に**やらないと URL 書き換え直後に 404 になる
- **4 を 5 より先に**やらないと、企業が新規追加したステップの URL にプレースホルダーが付かない
- **7 を 3・4 より先に**やると、旧コードが重複 config を作りうる
- 案C（近傍探索）を保険として入れるなら 2 の直前。**5 が完了したら撤去する**（#2028 コメントの方針どおり）

### 7.5 `{step_access_uid}` の解決失敗を `routeControlEnabled: false` に乗せない

`resolveServerSidePlaceholders` は現在、`{seminar_access_uid}` を解決できないと `null` を返し、
呼び出し側 `:84` が `{ routeControlEnabled: false }` を返してフロー制御を丸ごと落とす（#2031 / #2035）。

`{step_access_uid}` は**行自身の NOT NULL カラムから解決するので原理的に失敗しない**が、
実装をこの失敗経路に相乗りさせると、将来の変更で #2031 と同じ「1 つ解決できないと全部死ぬ」を
別種別にも広げてしまう。**`{step_access_uid}` の置換は `null` を返し得ない別関数として実装し、
既存の seminar 解決とは分ける**こと。

また `:43-44` の「`{seminar_access_uid}` を含む行が無ければ早期 return」の分岐は、
`{step_access_uid}` の置換をスキップしないよう構造を見直す必要がある。

---

## 8. 解けない範囲 / 別 issue へ切り出す内容

§0 の決定 4 により、`movieSeminar` と `aiInterview` は本 issue のスコープ外。
以下は**そのまま issue 本文の素材として使える形**でまとめている。

### 8-1. 【別 issue】AI 面接ステップを 1 募集に複数置けるようにする

**何が起きるか**: 採用フローに AI 面接ステップを 2 つ置くと、(a) 設定内容が共有され、
(b) 応募者は 2 つ目に到達できない。ローカル DB に `aiInterview × 2` の募集が既に 3 件存在する（§1.5）。

**なぜ本 issue で解けないか**:

- `JobInterviewConfig.jobId` が `@member-10`（`prisma/schema.prisma:764`）、`jobCode` も `@member-10`（`:765`）。
  **`jobRouteUrlId` を足しても複数化できない**。unique の撤廃と `JobInterviewSection`
  （`:801-820`）の紐付け見直しが要る
- URL も難しい。aiInterview ステップは 3 行構成
  （`/interview-setup/enter-name/` + `/interview-setup/camera-check` + `/v2/interview/custom/{companyCode}`。
  `src/components/contents/recruitment-flow/hooks/use-recruitment-flow-step.hook.ts:169-170`）で、
  これらは **middleware の matcher 対象**（`wing-frontend/src/middleware.ts:103`, `:113`）かつ
  `interviewSetupRedirect`（`src/middleware/interview-setup-redirect.ts`）の対象。
  採用フロー以外の導線からも使われる共有パスのため、動的セグメント化の影響範囲が大きい

**対象ファイル**:
`wing-frontend/prisma/schema.prisma:762-781` / `:801-820`、
`company-web/src/libs/interview-config.server.ts`（+ `src/app/api/companies/[companyCode]/jobs/[jobCode]/interview-config/`）、
`company-web/src/components/contents/recruitment-flow/hooks/use-recruitment-flow-step.hook.ts:169-170`、
`wing-frontend/src/middleware.ts:103`, `:113`、`wing-frontend/src/middleware/interview-setup-redirect.ts`

**短期の緩和策（別 issue に含めることを提案）**:
採用フロー設定画面で **「AI 面接ステップは 1 募集につき 1 つまで」を UI で強制**する。
既存の `aiInterview × 2` 募集をどう扱うか（警告のみ / 保存不可）の仕様判断が要る。

### 8-2. 応募者情報ステップ（`personalInfo`）— 本 issue で部分的に解ける

`JobEntryMovieConfig` 側（`enableApplicantInfo` 等の表示設定）は `jobRouteUrlId` で分離できる。
しかし**項目実体である `JobApplicantAdditionalInfoConfig` は `jobId` 単位**
（`prisma/schema.prisma:1025-1049`。unique なし・`@@index([jobId])` のみ。
`src/libs/job-entry-movie-configs.server.ts:800-840` の `syncAdditionalInfoConfigs(tx, jobId, ...)`）。
応募者側 `personal-info/page.tsx:31` も `getPersonalInfoForm(userId, jobId)` で募集単位。

**残ること**: 応募者情報ステップを 2 つ置いても、**表示/必須の項目設定は 2 つで共有される**。
URL は分かれるので**到達性は直り**、「同じ項目セットを 2 回聞く」挙動になる。
仕様として許容するかは §10-1。項目実体の分離は必要なら別 issue。

### 8-3. 【別 issue】動画説明会ステップを 1 募集に複数置けるようにする

**何が起きるか**: 動画説明会ステップを 2 つ置くと、両方が同じセミナーを指し、応募者は 2 つ目に到達できない。
どのセミナーが編集対象になるかも非決定。ローカル DB に `movieSeminar × 2` の募集が 2 件、
同一 job に複数セミナーを持つ募集が 2 件（3 件 / 2 件）存在する（§1.5）。

**なぜ本 issue で解けないか**:

- `SeminarInfo` に `jobId` の unique が無く（`prisma/schema.prisma:822-846`）、取得側が非決定:
  - company-web `src/libs/seminars.server.ts:325-337` `getSeminarInfoByJobId` … `findFirst` + `orderBy: { id: 'desc' }`
  - wing-frontend `src/libs/seminars.server.ts:63-86` `getPublishedSeminarInfoByJobId` … `isOpen: true` を
    `createdAt desc` で取り、公開期間内の先頭
- URL は `/movie-seminar/{seminar_access_uid}/1` で、**セミナーが 1 つしか解決されない以上、
  2 つのステップは同じ URL になる**。`{step_access_uid}` を足すと
  `/movie-seminar/[seminar_access_uid]/[movie_id]` のルート形状が変わる
  （middleware matcher `/movie-seminar/:path*`（`wing-frontend/src/middleware.ts:118`）も対象）
- **クエリパラメータでの識別は使えない**。`decideUrlSyncAction` が pathname のみで照合するため
  （`wing-frontend/src/libs/route-plan-url-sync.ts:40-41`）

**恒久解の方向（推奨）**: `SeminarInfo.jobRouteUrlId` を追加してステップごとに別セミナーを紐付ける。
そうすれば `seminarAccessUid` が自然に異なり、**URL は現在の形のまま一意になる**。ルート形状を変えずに済む。

**対象ファイル**:
`wing-frontend/prisma/schema.prisma:822-846`、
`wing-frontend/src/libs/seminars.server.ts:63-86`、
`wing-frontend/src/libs/route-urls-extension.ts:39-58`、
`company-web/src/libs/seminars.server.ts:325-337`、
`company-web/src/components/features/agenda/recruitment-flow-contents/movie-seminar-content/hooks/use-seminar.hook.ts`

**関連**: #2031 / #2035（公開セミナー未解決でフロー制御が丸ごと死ぬ）は本件と独立に残る。

### 8-4. 終了画面などの種別なし行 — スコープ外

`flowStepType = null` の行（`/introduction` / `/interview-results/thank-you`。
`src/libs/job-route-urls.server.ts:311-364`）は config を持たないため config 分離は不要。
ただし同じ URL を 2 回置けば Route Plan の照合は同じ問題を起こす。**今回は対象外**。

### 8-5. スコープ整理

| | 本 issue（#2027） | 別 issue |
|---|---|---|
| chat / form / entryMovie | ○ URL 一意化 + config 分離 | — |
| personalInfo | ○ URL 一意化 + config 分離 | 項目実体（`JobApplicantAdditionalInfoConfig`）の分離（必要なら） |
| movieSeminar | — | §8-3（`SeminarInfo.jobRouteUrlId` 追加） |
| aiInterview | — | §8-1（`JobInterviewConfig` の複数化 / 短期は UI で 1 つまで制限） |
| 付随バグ（§1.2 #6〜#9） | #6（`findJobEntryMovieConfig` の誤着弾）は本対応に含める | #7 / #8 / #9 は別 issue（#8 は本対応に含める案もある。§10-5） |

---

## 9. PR 分割案

`wing-1/.claude/skills/release-strategy` の「安全な追加を先にマージし、既存変更は検証後」に従う。
リスクレベル: **低 = DB の additive 変更・新規ファイル / 中 = 既存コード変更 / 高 = 既存ロジック変更**。

**PR 本数は初版から変わらず 12 本。案D 採用による差分は PR 1 と PR 3 の内容のみ**（下表の「案D での差分」欄）。

| PR | リポジトリ | 内容 | リスク | 依存 | 案D での差分 |
|---|---|---|---|---|---|
| **1** | wing-frontend | **M1a**（`job_route_urls.step_access_uid` 追加 + unique）+ **M1b**（`job_entry_movie_configs.job_route_url_id` 追加 + FK + index + backfill）+ `schema.prisma` | 低 | — | **migration が 1 本 → 2 本に増えた**（独立なので 1 PR にまとめる。分けてもよい） |
| **2** | wing | **schema 同期**（`npm run db:setup` の差分コミット） | 低 | 1 | — |
| **3** | wing-frontend | **`{step_access_uid}` のサーバー解決**（`route-urls-extension.ts` の select に `stepAccessUid` 追加 + 置換関数を seminar 解決とは別に実装（§7-5））+ テスト | 低 | — | **`RouteUrlEntry` への型追加が不要になり、初版より小さくなった** |
| **4** | wing-frontend | **動的セグメントページ追加**（`/chat-interview/[stepId]` / `/entry-movie/[stepId]` / `/personal-info/[stepId]`）。中身は旧ページと同一実装（この時点では `flowStepType` で引く） | 低（新規ファイルのみ・旧ページは残す） | 3 | — |
| **5** | wing | **config API に `jobRouteUrlId` を追加**（`getJobEntryMovieConfig` / `createEntryMovieConfig` / GET の query）+ フォールバックに決定的 `orderBy` + `findJobEntryMovieConfig` の誤着弾修正（§1.2 #6） | 中 | 2 | — |
| **6** | wing | **URL テンプレートの一元化**（`FLOW_STEP_URL_TEMPLATES` を `src/types/recruitment-flow.ts` へ。`buildNewStepUrls` / `buildInitialRouteUrlRows` が参照）+ `{step_access_uid}` 付与 | 中 | 5 | プレースホルダー名のみ変更 |
| **7** | wing | **ステップ id を行 id ベースへ**（`recruitment-flow.server.ts` の `select` に `id` 追加・`RecruitmentFlowStepData.id` の意味変更・`recruitment-flow.tsx:120-299` の add/delete/swap 再計算の書き換え） | **高** | 6 | — |
| **8** | wing | **編集 UI を行単位 config へ**（`RecruitmentFlowContent` に `jobRouteUrlId` を渡す・chat / form / personalInfo の 3 hook を `?jobRouteUrlId=` へ・`ensureFlowStepConfig` を行単位化・テンプレート作成の `new Set` 重複排除（`use-recruitment-flow-step.hook.ts:363-367`）を撤廃） | **高** | 7 | — |
| **9** | wing-frontend | **M2 migration**（既存 URL の書き換え） | 中（応募者の URL が実際に変わる） | 4, 8 | — |
| **10** | wing-frontend | **応募者側 config 取得の切替**（`[stepId]` の uid → `step_access_uid` × セッション `job_id` で行を特定 → `jobRouteUrlId` で設問を引く。`getEntryMovieQuestions` に `jobRouteUrlId` オプション追加） | **高** | 9 | 行の特定が id 直参照から uid 照合になった |
| **11** | wing-frontend | **M3 migration**（`@@unique([jobId, flowStepType])` 撤廃）+ wing への schema 同期 | 中（不可逆） | 10 | — |
| **12** | wing-frontend | **旧静的ページの撤去** | 中 | 11 + 猶予期間 | — |

マージ順序: `1 → 2 → 3 → 4 → 5 → 6 → 7 → 8 → 9 → 10 → 11 → 12`。
3・4 は 1・2 と並行可（DB に依存しない。PR 3 の select に `stepAccessUid` を足す部分だけ M1a に依存するので、
厳密には **3 は 1 の後**）。

### 検証方法

| PR | 検証 |
|---|---|
| 1 | ローカル DB で `step_access_uid` が全 2558 行に**互いに異なる値**で入ったことを SQL で確認（`SELECT count(*), count(DISTINCT step_access_uid) FROM job_route_urls;`）。backfill 後に「(job, type) あたり 1 行」「孤児 config が NULL のまま」も確認。§6.5 の重複確認クエリが 0 行 |
| 3 | `route-urls-extension` の unit test に「`{step_access_uid}` を含む行 / 含まない行 / `{seminar_access_uid}` と併存する行」ケース追加。**seminar 解決が失敗しても step の置換は影響を受けないこと**（§7-5） |
| 4 | 動的セグメント URL に直接アクセスして旧ページと同じ描画になること |
| 5 | 既存の 9 呼び出し箇所（§7.2）が全て従来どおり動くこと（vitest + 手動） |
| 7, 8 | company-web の E2E（`src/e2e/specs/recruitment-flow/`。`.claude/work/20260725-recruitment-flow-e2e-plan.md`）に **「同種ステップを 2 つ作り、片方を編集してもう片方が変わらない」spec を追加**。これが本 issue の受け入れ条件 |
| 9, 10 | ステージングで `chat × 2` のフローを作り、応募者として 1 つ目 → 2 つ目 → リロード → ブラウザバック → URL 直打ちを確認（#2028 の受け入れ条件）。**別募集の uid を URL に貼っても 404 になること**（改ざん耐性） |
| 11 | 撤廃前に §6.5 の重複確認クエリ |

**注意**: company-web の CI 実効ゲートは lint / format:check のみで、tsc・vitest は main 時点で既存 failure がある。
PR 7・8 のような広範な変更は**ローカルで tsc / vitest を回し、既存 failure との差分**を確認する。

---

## 10. 未決事項（人間の判断が要る論点）

初版の未決 1（id 露出の可否）は §0 の決定で解決、未決 2・4（movieSeminar / aiInterview のスコープ）は
「別 issue に切り出す」で決着したため削除した。残りは以下。

1. **`personalInfo` ステップを 2 つ置いたとき、項目設定を共有したままでよいか。**
   「同じ項目セットを 2 回聞く」挙動を許容するか、そもそも UI で 1 つまでに制限するか（§8-2）。

2. **応募者詳細・面談ログの 5 hook（§7.2 の 5〜9）を「代表 1 件フォールバック」のまま置くか、
   回答側から config を辿る形に直すか。**
   同種ステップが 2 つある募集では、応募者詳細の表示が片方の設問だけになる。

3. **旧静的ページ（`/chat-interview/` 等）の撤去タイミング。**
   sessionStorage の寿命に依存するため厳密な期限が決められない。1 か月を提案。

4. **`job_route_url_masters` 経由のフローをどうするか。**
   master 行は募集横断のため `{step_access_uid}` を持てない（§2 案D-1 の短所）。
   master 経由の募集で同種ステップが複数あるケースが存在するかは**未確認**（§11）。

5. **付随バグ #7（`softDeleteEntryMovieAssetsByJobId` の 1 件だけ削除）・#8（`deleteJobRouteUrl` の孤児）・
   #9（複製で config がコピーされない）を本対応に含めるか、別 issue にするか。**
   §8-5 では別 issue を提案しているが、#8 は行単位化後に「行を消したら config も消す」を
   同時に入れるほうが自然（本対応に含める案もある）。

---

## 11. 未確認事項

本書を書く過程で**確認できなかった**もの。実装前に埋める必要がある。

- **本番・staging の実データ**。§1.5 はすべてローカル DB（`localhost:5432/wing`）の観測結果。
  本番で「同種ステップ 2 つ以上」「孤児 config」「`url` が 3 パス以外の行」がどれだけあるか、
  `job_route_urls` の行数がどれだけあるか（M1a のテーブル書き換え時間に影響）は未確認。
  → M2 の `UPDATE` 条件の妥当性は本番データを見てから確定する。
- **`ADD COLUMN … NOT NULL DEFAULT gen_random_uuid()` が既存行に行ごとに異なる値を入れること**。
  ローカル DB で `gen_random_uuid()` が `provolatile = 'v'`（volatile）であることは確認したが、
  **書き込み権限が無いため実際の `ALTER TABLE` 挙動は未検証**。Postgres の仕様上そうなるはずだが、
  M1a 適用時に `count(DISTINCT step_access_uid) = count(*)` を必ず確認すること。
- **Prisma が `@default(dbgenerated("gen_random_uuid()"))` を migration SQL にどう出力するか**。
  デフォルト句が出力されない場合、生成された `migration.sql` を手で修正する必要がある（§5.2）。
- **master 経由（`job_route_url_masters`）のフローの実運用状況**（§10-4）。
- **`entryMovie` 種別の実運用**。`FLOW_STEP_TYPES` には含まれる（`src/types/recruitment-flow.ts:23`）が
  「ステップを追加」メニューには出ない（`:46-53`）。`job_route_urls` に
  `flow_step_type = 'entryMovie'` の行が本番にあるかは未確認。
- **`resolveServerSidePlaceholders` の解決漏れ時の実挙動**。`{step_access_uid}` が client まで漏れた場合に
  `use-next-controller.hook.ts` がエラー表示で止まることはコード上そう読めるが、実機未確認。
- **Next.js App Router で静的ページと `[stepId]` 動的ページを共存させたときの優先順位**。
  仕様上は静的優先だが、本プロジェクトのバージョンでの実挙動は未確認（PR 4 で要検証）。
- **#2030（動画説明会ステップからのセミナー新規作成）の実装状況**と本設計の干渉。
