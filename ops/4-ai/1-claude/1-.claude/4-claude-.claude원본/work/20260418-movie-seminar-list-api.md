# To Do リスト

参考実装: `src/components/contents/job-list/` と `src/components/contents/job-list/hooks/use-job.hook.ts`（React Query + `fetchWithCsrf` + `invalidateQueries` パターン）

- [x] 1. サーバーコンポーネントでの動画セミナー一覧取得（#1165 でマージ済み）
  - `services/company-web/src/components/contents/movie-seminar/movie-seminar.tsx` で `getServerSession()` → `findCompanyOrError(session.companyCode)` → `getSeminarInfos(company.id)` を呼び出して初期データを取得する
  - 取得したデータを `MovieSeminarList` に `initialData` props として引き渡す
  - `MovieSeminarList` 側で `initialData?: Seminar[]` を受け取れるように props を追加する

- [x] 2. `useSeminar` フックのAPI連携（#1168 でマージ済み）
  - `list/hooks/use-get-seminars.hook.ts` の `DUMMY_SEMINARS` を削除する
  - React Query (`useQuery`) を使って `GET /api/companies/[companyCode]/seminars` から取得する実装に変更する（`initialData` を受け取れるようにする）
  - `movie-seminar-list.tsx` 側で `useEffect` + `getSeminars()` の初期呼び出しを削除する

- [x] 3. 公開設定の保存API連携（#1166 でマージ済み）
  - `movie-seminar-list.tsx` の `handleOpenStatusSave` で `fetchWithCsrf` 経由で `PATCH /api/companies/[companyCode]/seminars/[seminarId]` を呼び出す実装に変更する
  - 成功時: `addToast({ message: '公開設定を更新しました。', state: 'success' })` + `invalidateQueries` で一覧再取得 + モーダルを閉じる
  - 失敗時: `addToast({ message: '公開設定の更新に失敗しました。', state: 'error' })`
  - 既存のダミー成功メッセージ「動画セミナーを公開しました。」を差し替える

- [x] 4. セミナー削除のAPI連携（#1170 でマージ済み）
  - `list/hooks/use-delete-seminar.hook.ts` の `console.log` を削除する
  - `useMutation` で `DELETE /api/companies/[companyCode]/seminars/[seminarId]` を呼び出す実装に変更する
  - 成功時: `addToast({ message: '動画セミナーを削除しました。', state: 'success' })` + `invalidateQueries` で一覧再取得 + 削除モーダルを閉じる
  - 失敗時: `addToast({ message: '動画セミナーの削除に失敗しました。', state: 'error' })`
  - `movie-seminar-list.tsx` 側で `deleteSeminar` 後の手動 `getSeminars()` 呼び出しを削除する

- [x] 5. 編集画面の動画セミナー取得API連携（#1169 でマージ済み）
  - `form/hooks/use-get-seminar.hook.ts` の `DUMMY_SEMINARS` を削除する
  - `useQuery` で `GET /api/companies/[companyCode]/seminars/[seminarId]` から取得する実装に変更する（編集・コピー画面で利用）
  - 取得失敗時のエラートーストを出す
  - 取得中のローディング状態を `useGetSeminar` の戻り値に追加して `movie-seminar-form.tsx` 側で利用できるようにする

- [ ] 6. 動画セミナー新規作成のAPI連携
  - `form-footer/movie-seminar-form-footer.tsx` の `alert('保存する')` を削除する
  - フォームの状態（title / description / movieInfos）を `MovieSeminarForm` から Footer に受け渡す仕組みを追加する
  - `useMutation` で `POST /api/companies/[companyCode]/seminars` を呼び出す実装を追加する
  - 成功時: `addToast({ message: '動画セミナーを登録しました。', state: 'success' })` + 一覧画面 (`/movie-seminar`) に遷移
  - 失敗時: `addToast({ message: '動画セミナーの登録に失敗しました。', state: 'error' })`

- [ ] 7. 動画セミナー編集のAPI連携
  - `useMutation` で `PUT /api/companies/[companyCode]/seminars/[seminarId]` を呼び出す実装を追加する
  - 成功時: `addToast({ message: '動画セミナーを更新しました。', state: 'success' })` + 一覧画面に遷移 + 該当キャッシュを `invalidateQueries`
  - 失敗時: `addToast({ message: '動画セミナーの更新に失敗しました。', state: 'error' })`

- [ ] 8. 動画セミナーコピーして新規作成のAPI連携
  - コピー画面のフォーム送信で `POST /api/companies/[companyCode]/seminars` を呼び出す実装を追加する（新規作成と同じエンドポイント、初期値のみコピー元から流用）
  - 成功時: `addToast({ message: '動画セミナーを登録しました。', state: 'success' })` + 一覧画面に遷移
  - 失敗時: `addToast({ message: '動画セミナーの登録に失敗しました。', state: 'error' })`

- [ ] 9. 動画コンテンツ登録モーダルのAPI連携
  - `movie-form-modal/movie-form-modal.tsx` の `handleSave` 内 `// TODO: 保存ロジック` を実装する
  - `movies/upload-url` から署名付きURLを取得し、GCSへ動画/サムネイルをアップロードする
  - アップロード後にフォームの `movieInfos` へ反映する
  - 成功時: `addToast({ message: '動画コンテンツを登録しました。', state: 'success' })`
  - 失敗時: `addToast({ message: '動画コンテンツの登録に失敗しました。', state: 'error' })`

- [ ] 10. 動画セミナーのSeedダミーデータ追加
  - `ilink-frontend/prisma/seeds/development/` 配下に動画セミナー用のSeedファイルを追加する
  - 投入するデータは以下のPRで削除されたダミーデータを参考にする
    - 一覧データ: https://github.com/jsontyper/ilink/pull/1168/files （`use-get-seminars.hook.ts` の `DUMMY_SEMINARS`: 公開中/停止中/公開予定 の3パターン）
    - 詳細データ: https://github.com/jsontyper/ilink/pull/1169/files （`use-get-seminar.hook.ts` の `DUMMY_SEMINARS`: 動画コンテンツ付きのセミナー詳細）
  - `seed.ts` の `seedDevOnly` から呼び出す
  - 動作確認: `npm run db:setup` 実行後、`/movie-seminar` でSeedデータが表示されること
