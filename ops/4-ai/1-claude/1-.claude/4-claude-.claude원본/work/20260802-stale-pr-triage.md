# 塩漬けPR棚卸し 判定表（2026-08-02 実施）

オープンPRのうち、2026年5月〜7月中旬起票で停滞している 22 本＋dependabot 5 本を調査した結果。
調査方法: 各PRの diff・base ブランチの生死・origin/main の現行実装・後継/マージ済みPR検索による裏取り（読み取り専用、close/コメントは未実施）。

## サマリ

| 判定 | 本数 | PR |
|---|---|---|
| close推奨 | 15 | #1238, #1261, #1263, #1264, #1267, #1292, #1308, #1311, #1313, #1314, #1318, #1352, #1373, #1604, #1728 |
| 要リベース/再着手 | 8 | #1278, #1609, #1646, #1653, #1657, #1705, #1851, #1866 |
| 要作者確認 | 3 | #1397, #1607, #1798 |
| 継続（マージ可） | 1 | #1591（承認済み・CLEAN） |

### 特に重要な発見

1. **セキュリティ C-2（署名検証なしJWT）が未修正のまま残存**: #1646/#1657 の指摘のうち C-1 は #1777、H-1 は #2097 で解決済みだが、C-2 は main・release 双方で未修正。`src/libs/auth.server.ts:69` と `src/middleware/auth-guard.ts` が `decodeToken`（署名・iss・aud 検証なし）でページ/SSR 認証を通しており、API 層（`verifyFirebaseToken` 済み）と非対称。**C-2 のみの小PRに作り直して最優先で対応すべき**。
2. **issue #1771（面談ログのエラー検知列）はクローズ済みだが実装が main 未着地**: 対応PR #1790 のマージ先が `feature/interview-log`（#1705 のブランチ）だったため、main にも release にも入っていない。完了扱いなのに未リリースのギャップ。
3. **#1591（Dockerfile npm ci 化）は即マージ可能**: 承認済み・MERGEABLE/CLEAN。過去に npm ci → npm install へ戻した原因（Alpine のオプショナル依存解決失敗）は、現行 lockfile に musl 系エントリが入っており解消済みと見られる。初回 Cloud Build のみ要確認。
4. **dependabot 5本は全て obsolete**: bump 先バージョンは npm audit fix（#2009）等で main の lockfile に達成済み（同版または上回る）。

---

## dependabot（5本・全て close推奨）

| PR | パッケージ | bump 先 | main の現行 | 状態 |
|---|---|---|---|---|
| #1352 | @tootallnate/once | 2.0.1 | 2.0.1 | MERGEABLE だが不要 |
| #1267 | fast-xml-builder | 1.2.0 | 1.3.0 | CONFLICTING |
| #1264 | basic-ftp | 5.3.1 | 5.3.1 | MERGEABLE だが不要 |
| #1263 | axios | 1.15.2 | 1.18.1 | CONFLICTING |
| #1261 | ip-address | 10.2.0 | 10.2.0 | MERGEABLE だが不要 |

---

## バッチA: 5月起票の古いシリーズ

### #1238 feat(page): /debug/e2e-runner 画面 + components
- 作者/状態: hirokist06 / open / base:`feature/e2e-runner-api` / 最終更新 2026-05-03
- 裏取り: スタック土台の #1236・#1237 も open 放置で、main に `E2eRun` モデルも `/api/debug/e2e-runs` も無い。E2E は 2026-07-25 に Playwright ベース（`playwright.config.ts`＋`src/e2e/`）で別方式が main に着地済み。
- **判定: close推奨**（スタックの #1236 / #1237 も同時に close）

### #1308 / #1311 / #1313 / #1314（R① エビデンスモーダル系 4本）
- 作者/状態: hirokist06 / 全て draft / #1308 のみ base:main、他3本は base:`feature/r1-jsontyper-ai-intv-evidence-modal`（=#1308 のブランチ）
- 裏取り:
  - #1308: 追加しようとしている `Evidence`/`EvidenceLabel` 型は後発 #1310（6/13 マージ）が `src/types/feedback-report/overall-evaluation.ts` に実装済みで重複になる。バックエンドの evidences 出力（Phase 2）も未着手。CONFLICTING。
  - #1311: base が #1308 で、依存型もスタック内にしか無く単独成立しない。
  - #1313: main の tasks.md に「`VideoTimelineMarkers` 方式（#1492 merged）へ置換され廃止」と明記。後継が main にマージ済み。
  - #1314: ゲート対象の `EvidenceCard`/`EvidenceVideoModal` が main に存在しない。
- **判定: 4本とも close推奨**。順序: 子3本（#1311/#1313/#1314）→ #1308 の順で close（ブランチ削除前に子を処理）。「引用文クリック→動画シーク」の UX 自体は main に無いので、やるなら #1310 の型を起点に新規起票。

### #1318 docs(ai-insight): PR一覧 (pr-list.md)
- 作者/状態: hirokist06 / open / CONFLICTING / 最終更新 2026-05-17
- 裏取り: PR一覧の一元追跡運用は採用されず（work-rules/README に導線なし）、内容は1300番台までのスナップショットで2.5ヶ月分陳腐化。
- **判定: close推奨**

### #1373 確認後削除：Tailwind v4→v3 ダウングレード共有資料
- 作者/状態: quqjp / draft / 最終更新 2026-06-01
- 裏取り: main は v4 のまま（`tailwindcss: ^4`＋`@member-14` で v3 形式 config を橋渡し）8ヶ月安定稼働。ダウングレード方針自体が採られなかった。
- **判定: close推奨**（作者に一報のうえ）

### #1397 docs: AI面接募集IDの数値対応 仕様確認・設計提案
- 作者/状態: en-yuma-ogawa / draft / 最終更新 2026-06-03
- 裏取り: `oauths/jobs` が数値 id を返していない事実は現在も正しく、後継実装も無い。ただし提示した確認事項4点への依頼元回答の形跡がない。
- **判定: 要作者確認**（依頼元から回答が来ていないなら案件ごと close）

---

## バッチB: 6月〜7月上旬

### #1278 sonar 連携テストユーザ「青空 太郎」除外フィルタ
- 作者/状態: masanari9256 / open / CONFLICTING / 最終更新 2026-05-12
- 裏取り: 問題は未解決だが、`user-email-filter.server.ts` はその後4回改修され raw SQL 版 `getFilteredEmailDomainConditionSql`（面談ログ一覧で使用）が追加。Prisma 条件しか触らない本 PR の差分では面談ログ側が素通り。対の wing-frontend #3976 も未マージ。
- **判定: 要リベース/再着手**（raw SQL 経路への追随が必須）

### #1292 応募者一覧の ATS ID ソート
- 作者/状態: masanari9256 / open / CONFLICTING / 最終更新 2026-06-07
- 裏取り: ソート自体は未実装だが、#1159（面談ログのソート/フィルター）が component-ui `SelectSort` 直接利用＋`sortKey`/`sortOrder` バリデーションの既定パターンを確立済み。本 PR の独自 `shared/select-sort` は方針と衝突し、列順変更は後発の仕様決定（ATS ID 列の条件付き表示等）を巻き戻す。
- **判定: close推奨**（#1159 パターンで作り直しが早い）

### #1591 Docker ビルドを npm ci に変更
- 作者/状態: Orust / open / MERGEABLE CLEAN / hirokist06 APPROVED 済み / 最終更新 2026-06-25
- 裏取り: main の Dockerfile は今も `npm install`。9239c4de が明示的に本 PR へ切り出した経緯があり宙に浮いている。過去の npm ci 失敗要因（Alpine の musl 依存）は現行 lockfile で解消済みと見られる。
- **判定: 継続（そのままマージ可）**。マージ後の初回 Cloud Build のみ確認。

### #1604 アジェンダ機能(v1)の feature gate 撤廃
- 作者/状態: z-rei / open / CONFLICTING / 最終更新 2026-06-29
- 裏取り: #1708（7/9 マージ）が募集単位オプトイン（`job.enableAgenda || isFeatureAccessible`）＋CS用トグルで解決済み。今 `true` 固定を入れると募集単位制御を壊す退行。
- **判定: close推奨**

### #1607 docs: ATS連携の確認事項への回答
- 作者/状態: hirokist06 / open / MERGEABLE / 最終更新 2026-06-29
- 裏取り: 項目4「ドメイン許可リスト管理なし」は #1723 の `Company.iframeApprovedDomain` 導入で既に誤り。#2097 の閲覧トークン化で項目1の記述も古くなる。
- **判定: 要作者確認**（更新してマージ or `(ats)/README.md` に集約済みとして close）

### #1609 docs: 募集作成を jobs.json に寄せ切る要件定義
- 作者/状態: Orust / open / MERGEABLE / 最終更新 2026-07-03
- 裏取り: A-1 は #1650 マージ＋#2081 進行中、A-2 スコープアウト、A-3 対応済み、A-6 は方針逆転（wing-frontend #4700 で showPeriod 除去、#2083 が任意入力へ）。生きているのは A-1 の applicant-id と A-5（interviewLimit 100）のみ。
- **判定: 要リベース/再着手**（残項目だけに書き直さないと陳腐化した計画が正典化する）

### #1646 docs(security): 脆弱性調査レポート
- 作者/状態: hirokist06 / draft / MERGEABLE / 最終更新 2026-07-03
- 裏取り: C-1 は #1777 で、H-1 は #2097 で解決済み。**C-2 のみ未修正**。H-2〜H-6・Medium 以下を追跡する issue は存在せず、本 PR が唯一の記録。
- **判定: 要リベース/再着手**（ステータス反映して更新 or 残指摘を issue 化してから close。無言 close は記録喪失）

### #1653 allowlist外の現行値を持つ既存募集の編集救済
- 作者/状態: Orust / draft / CONFLICTING / 最終更新 2026-07-06
- 裏取り: 問題は main で今も再現（`job-form.tsx:190-191` が現行値を null に潰す、PUT の検証が既存値取得より前）。差分は小さく、main リベース＋#2081 の allowlist 追加との突き合わせで復活可能。
- **判定: 要リベース/再着手**

### #1657 fix(security): クロステナント脆弱性修正 (C-1/C-2/H-1)
- 作者/状態: hirokist06 / draft / CONFLICTING / 最終更新 2026-07-03
- 裏取り: C-1 は #1777（免除条件は SUPER_ADMIN ロールという別設計）、H-1 は #2097 で解決済み。**C-2（`auth.server.ts:69`・`auth-guard.ts` の `decodeToken`）だけ未修正**。このままリベースすると #1777/#2097 と衝突。
- **判定: 要リベース/再着手（C-2 のみの2ファイル小PRに作り直し）**。前提: `FIREBASE_PROJECT_ID` 未設定だと全リクエスト未認証になる点は有効。

---

## バッチC: 7月の停滞 draft / 中途ブランチ

### #1705 面談ログUIの中途ブランチ
- 作者/状態: en-donghwayang / open / CONFLICTING / 最終更新 2026-07-28
- 裏取り: 分割先 #1929〜#1934 は全てマージ済み。実差分は14ファイルまで縮小したが空ではない: (1) エラー検知列＋qualityMonitor 集計（#1790 が feature ブランチにしかマージされず main 未着地。issue #1771 はクローズ済み）、(2) session-scope hook の select 拡張、(3) サンプル社87APレポート微修正、(4) drawer スクロールバー調整。625行の stories は #2003 の方針（features 配下 stories 削除）に反するため持ち込まない。
- **判定: 要リベース/再着手**（残差分を main 基点の小PRに切り出して回収→本体 close）

### #1728 応募者向けレポート token 閲覧API（SMB #1659）
- 作者/状態: en-yuma-ogawa / open / CONFLICTING / 最終更新 2026-07-09
- 裏取り: 同一作者の後発 #1974 が方式置き換え（企業スコープ Bearer token）を明記し、3経路＋token 発行 API＋導線まで上位互換で実装済み。残すと `interview-logs.tsx` の二重変更要因。
- **判定: close推奨**（レビューは #1974 に一本化。#1974 は未マージなので先に close しないこと）

### #1798 unknowns スキル追加
- 作者/状態: Orust / draft / MERGEABLE / 最終更新 2026-07-12
- 裏取り: wing に同等スキルは無いが、移植元の wing-frontend #4716 は未マージ close され、代わりに `discovering-unknowns`（#4717）が採用された。見送られた版の移植になっている。
- **判定: 要作者確認**（このまま入れるか `discovering-unknowns` を移植し直すか）

### #1851 YAMLベース既存募集のアジェンダバックフィル基盤
- 作者/状態: Orust / draft / MERGEABLE / 最終更新 2026-07-16
- 裏取り: バックフィル本体は未実装で価値が残るが、サンプル社87マスター upsert は seed CSV 側（#2078/#2079、v2/v3 整理）で解消済み。依存 CSV が7月末に大きく変わったため定義の作り直しが必要。
- **判定: 要リベース/再着手**

### #1866 allowReedit 永続化（#1782）
- 作者/状態: hirokist06 / draft / MERGEABLE / 最終更新 2026-07-17
- 裏取り: issue #1782 は open のまま、`JobRouteUrl` に `allow_reedit` カラム無し・未永続化のまま。依存する wing-frontend #4954（migration＋schema）が draft で停止中。
- **判定: 要リベース/再着手**（先に wing-frontend #4954 → schema 同期 → 本 PR リベースの順）

---

## 処理時の注意

- #1238 の close は同スタックの #1236 / #1237 も同時に処理する（ぶら下がり防止）。
- #1308 系はブランチ削除前に子3本（#1311/#1313/#1314）を先に close する。
- #1728 は #1974 のマージ（またはレビュー着手）を確認してから close する。
- #1646 は close する場合、未解決指摘（C-2・H-2〜H-6・Medium）の issue 化が先。
- 他作者の PR（#1278, #1292, #1373, #1604, #1728, #1798, #1851, #1397 など）は無言 close せず、判定根拠を添えて作者に確認・通知する。
