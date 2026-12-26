# アジェンダ（採用フロー）画面で他画面から戻るとデータが古い

作成日: 2026-09-12
最終更新: 2026-09-12
ステータス: 修正済み（#2540 / #2542 マージ・backmerge 済み）

## 症状（報告内容）

アジェンダ（採用フロー設定）画面でステップを設定したあと、募集設定（`/jobs/{jobCode}/edit`）へ遷移して保存し戻ってくると、画面のデータが古い状態のままになる。**再現性 100%**（履歴バック経由は必ず発生。サイドバーのボタンで往復した場合だけ再取得される）。

対象画面: `/jobs/{jobCode}/dashboard/agenda/recruitment-flow`

### 再現手順①（公開状態が古い）

1. 募集設定 `/jobs/{jobCode}/edit` で募集期間を「非公開」にして保存（`job-form.tsx:501` で `isActive = false` が送られる）
2. 保存後の `router.back()` でアジェンダ画面へ戻る
3. 「終わりに」の削除を押す → 「公開中の募集では、削除できません」が表示される（`recruitment-flow.tsx:211` の `isDeleteBlocked` が復元された古い `isPublished: true` を見る）
4. リロードすると表示されない

### 再現手順②（ステップ一覧が古い）

1. アジェンダ画面でチャットステップを追加（DB には行が作られるが、RSC は再取得されずローカル `setSteps` のみ）
2. サイドバーから募集設定へ遷移し、編集して保存
3. `router.back()` でアジェンダ画面へ戻る → 追加したチャットが消えている（bfcache に書き戻されたのは追加前のペイロード）
4. リロードすると表示される

## 前提: この画面のデータは 2 系統ある

| 表示箇所 | データ源 | 更新される条件 |
|---|---|---|
| 左カラム（ステップ一覧・並び順・ステップ名・公開可否の警告） | サーバーコンポーネント `page.tsx` の `initialSteps` → `useState`（`src/components/contents/recruitment-flow/recruitment-flow.tsx:89`）。react-query の管理外 | RSC（サーバーコンポーネント）の再取得のみ。この画面に `router.refresh()` は無い |
| 右カラム（各ステップの中身: 設問・案内文・セミナー等） | react-query の `useQuery` 10 本 | 各 hook の `invalidateQueries` のみ |

## 原因

### 原因1（主因）: 履歴バック時に Next.js が RSC を再取得しない

Next.js 16 のクライアントルーターは、**戻る/進む（履歴トラバーサル）では鮮度チェックを意図的にバイパス**して、離脱前の RSC ペイロードをそのまま復元する。

- `next/dist/client/components/segment-cache/bfcache.js:110-114`
  > During a back/forward navigation, it doesn't matter how stale the data might be. Pass -1 instead of the actual current time to bypass staleness checks.
- 復元経路: `router-reducer/reducers/restore-reducer.js:44,50` が `FreshnessPolicy.HistoryTraversal` を渡す → `ppr-navigations.js:610` が `readFromBFCache()` → ヒット時は `needsDynamicRequest: false`（サーバーに行かない）
- このキャッシュを捨てる手段は `router.refresh()`（`refresh-reducer.js:49`）か Server Action（`server-action-reducer.js:221`）だけ。company-web は Server Action 0 件、`router.refresh()` も entry-movie の 2 箇所のみで、**アジェンダ・募集設定には無い**

一方、通常のリンク遷移（`router.push`）では `staleTimes.dynamic` の既定値 0 により即座に期限切れ扱いとなり、RSC は毎回再取得される（`ppr-navigations.js:565` / `cache-map.js:148-149`）。

**つまり「戻り方」で挙動が変わる。**

| 戻り方 | RSC | 結果 |
|---|---|---|
| サイドバーから `router.push` で戻る | 再取得される | 左カラムは最新 |
| ブラウザの戻るボタン | **bfcache から復元** | 左カラムが離脱前の状態に戻る |
| 募集設定で保存 → `router.back()` | **bfcache から復元** | 同上。さらに募集設定の変更も反映されない |

**募集設定の保存後は必ず `router.back()` が走る**（`src/components/features/job-form/job-form.tsx:585-589`）。報告の「応募設定に遷移してから戻ってきたりすると古い」はこれで確定的に再現する。

補足: サイドバーのナビゲーションは全て `router.push`（`src/components/features/job-detail-sidebar/job-detail-sidebar.tsx:96,100,218` → `src/hooks/use-navigation-with-query.ts:22`）で、`<Link>` は使っていない（prefetch は効いていない）。

### 原因2: react-query の既定が実質「無期限キャッシュ」

`src/app/providers.tsx:42-47`

```ts
staleTime: 7 * 24 * 60 * 60 * 1000, // 1週間
gcTime:    7 * 24 * 60 * 60 * 1000, // 1週間
refetchOnWindowFocus: false,
```

この画面の `useQuery` 10 本は全て `enabled` 以外のオプションを指定しておらず、この既定を継承する。結果、**画面を離れて戻って再マウントしても再取得は走らない**（`refetchOnMount` の既定は true だが、データが fresh なので取りに行かない）。

自分の保存は各 hook が自分の queryKey を `invalidateQueries` しているため反映される（キー不一致は無い）。反映されないのは次のケース:

- 別タブ・別ユーザー・別画面での変更
- 保存 API が複数リソースをまたぐケース（下記 原因3）

### 原因3: サーバー props を変える書き込みが RSC を更新しない

| prop | 変える書き込み | 現状 |
|---|---|---|
| `interviewScreenUrl` | AI面接アジェンダ作成（`.../ai-interview-content/hooks/use-interview-config.hook.ts:233` → `src/libs/jobs.ts:36`）、テンプレート適用（`.../hooks/use-recruitment-flow-step.hook.ts:327-343`） | `jobInterviewConfig` のみ invalidate。**RSC prop は古いまま** |
| `initialSteps` | 「終わりに」保存が `job_route_urls.url` を PATCH（`.../ending-step-content/hooks/use-ending-step-content.hook.ts:144-150`） | 自分の key のみ invalidate |

`interviewScreenUrl` が古いまま AI面接ステップを追加すると、`createFlowStepRows`（`use-recruitment-flow-step.hook.ts:196-220`）が**古い面接画面 URL を行に焼き込む**（hook 自身のコメント 623-626 が同じ危険を明記）。

### 原因4: ステップ操作の失敗時に自己修復しない

`use-recruitment-flow-step.hook.ts:419-421` のコメントは「失敗時は onError で対象クエリを invalidate し、次回取得で DB の実状態に追従させる」と書いているが、invalidate 先 `['JobRouteUrls', companyCode, jobCode]`（:427）を**この画面では誰も読んでいない**（唯一の reader は別画面の `.../chat-log-tab/hooks/use-get-flow-steps.hook.ts:71`）。ステップ一覧は `initialSteps` → `useState` なので、invalidate では直らない。

ステップ追加・テンプレート適用は複数 API の非アトミックな連続呼び出しのため、途中で失敗すると画面（ローカル state）と DB が乖離し、**リロードするまで戻らない**。

### 原因5: そもそも保存されていない 2 つの値（「古い」に見える）

- **`allowReedit`（再編集の許可トグル）**: `JobRouteUrl` に保存先カラムが無く永続化していない（`use-recruitment-flow-step.hook.ts:512`, `recruitment-flow.tsx:365`）。ローカル state のみなので、画面を離れて戻ると既定値に戻る
- **「アジェンダ設定」モーダル**: `handleSave` が `addToast('設定を保存しました。')` を出して閉じるだけの未実装スタブ（`src/components/features/agenda/agenda-settings-modal/agenda-settings-modal.tsx:67`）。feature gate 配下だが、報告の URL には `access_code` が付いているため表示されている

## 対処（#2540 / #2542 で対応済み）

原則: **サーバー描画（RSC）に載る状態を書き換えたら、書き換えた側で `router.refresh()` を呼ぶ**（Next.js App Router の標準パターン）。1 と 2 は同じ原則の適用先が違うだけで競合しない。

1. **募集設定の保存後、`router.back()` の前に `router.refresh()`**（`job-form.tsx:588`）。再現手順①②とも直る → **PR #2540**
   - `router.refresh()` は呼び出し時点で同期的に `invalidateBfCache()` を実行する（`refresh-reducer.js` の `refreshDynamicData` 先頭。`app-router-instance.js` の `runAction` はキューが空なら reducer を同期呼び出しする）→ 直後の `router.back()` は `value.version < currentBfCacheVersion` でキャッシュミスになり、戻り先を再取得する
   - RESTORE は pending の refresh を discard する仕様（`app-router-instance.js` `dispatchAction`）なので `/edit` 自身の再取得は無駄打ちになるが害はない
   - `router.push` で明示的に戻る案は、`/edit` の入口が複数（募集一覧・サイドバー各画面）で戻り先が一意でないため却下。`router.back()` は維持する
2. **アジェンダ画面のステップ操作後に `router.refresh()`**（追加・削除・並び替え・リネーム・テンプレート適用）。ブラウザバックで戻るケースをカバーする → **PR #2542**（`onSettled` で成否を問わず実行。テンプレート適用は `interviewScreenUrl` prop も追従するため原因3の一部も解消）
   - 現在マウント中の画面は `useState(initialSteps)` のため、取り直した props をその場では反映しない（次回マウント時に反映）。原因4の「表示中の画面の自己修復」は本対応の範囲外
3. AI面接アジェンダ作成後の `router.refresh()`（原因3の残り。`use-interview-config.hook.ts` の `createAgenda`）
4. react-query の既定 staleTime を短くする（`providers.tsx:43`）。本件の再現手順とは無関係だが、別タブ・別ユーザーの変更が永久に反映されない
5. `allowReedit` の永続化、アジェンダ設定モーダルの保存実装（別issue相当）
6. サイドバーを `<Link href={buildPathWithQuery(...)}>` 化すると prefetch が効く（本件とは別の性能改善）

## 確認方法

DevTools の Network を開き、アジェンダ画面から離れて戻ったときに **RSC リクエスト（`?_rsc=` 付き）が飛んでいるか**を見る。飛んでいなければ bfcache 復元（原因1）。

## 参照

- `src/app/(entry)/jobs/[jobCode]/dashboard/agenda/recruitment-flow/page.tsx`
- `src/components/contents/recruitment-flow/recruitment-flow.tsx`
- `src/components/contents/recruitment-flow/hooks/use-recruitment-flow-step.hook.ts`
- `src/components/features/job-form/job-form.tsx:585-589`
- `src/app/providers.tsx:42-47`
- 既存記録: `.claude/work/20260619-recruitment-flow-save-verification.md`
