# n-kintai — NEWGATE 勤怠管理システム

## 技術スタック

| レイヤー | 技術 | 役割 |
|----------|------|------|
| UI | Next.js 14+ / TypeScript | 画面・APIレイヤー |
| スタイル | Tailwind CSS / shadcn/ui | UIコンポーネント |
| バリデーション | Zod | 入力チェック |
| バックエンド | Server Actions | バックエンド処理 |
| PDF | @react-pdf/renderer | 作業報告書出力 |
| DB | Supabase (PostgreSQL) | 勤怠・現場マスタ等 |
| 認証 | Supabase Auth | ユーザーCRUD |
| 権限 | Row Level Security | 管理者/一般の制御 |
| ホスティング | Vercel | 自動デプロイ（未定） |
| ソース管理 | GitHub | バージョン管理 |

---

## 前提条件

- Node.js 18.17 以上
- npm / pnpm
- Git
- Supabase アカウント（[supabase.com](https://supabase.com)）

---

## 環境構築手順

### 1. リポジトリのクローン

```bash
git clone git@github.com:NEWGATE-engineer/N-Kintai.git
cd n-kintai
```

### 2. パッケージのインストール

```bash
npm install
```

### 3. Supabase プロジェクトの作成

1. [supabase.com](https://supabase.com) にログインし、**New project** を作成
2. リージョンは **Northeast Asia (Tokyo)** を推奨
3. **Settings → API Keys** を開き、以下をコピーしておく
   - **Project ID** → URLの組み立てに使用（`https://{Project ID}.supabase.co`）
   - **Publishable key** → `sb_publishable_...` で始まるもの

### 4. 環境変数の設定

プロジェクトルートに `.env.local` を作成し、以下を記載：

```env
NEXT_PUBLIC_SUPABASE_URL=https://{Project ID}.supabase.co
NEXT_PUBLIC_SUPABASE_ANON_KEY=sb_publishable_...
```

> `.env.local` は `.gitignore` に含まれているため、Gitにはコミットされません。

### 5. Supabase テーブルの作成

Supabase ダッシュボードの **SQL Editor** を開き、以下のマイグレーションファイルの内容をコピペして実行：

```
supabase/migrations/20260326000000_create_initial_tables.sql
```

実行後、**Table Editor** に以下の6テーブルが表示されていれば完了：

| テーブル名 | 内容 |
|------------|------|
| `rounding_units` | 丸め単位マスタ |
| `users` | ユーザー |
| `sites` | 現場マスタ |
| `user_sites` | ユーザー×現場 アサイン管理 |
| `attendance_records` | 勤怠レコード |
| `monthly_closings` | 月次締め管理 |

### 6. 開発サーバーの起動

```bash
npm run dev
```

`http://localhost:3000` にアクセスして画面が表示されれば環境構築完了です。

---

## ディレクトリ構成

```
n-kintai/
├── supabase/
│   └── migrations/
│       └── 20260326000000_create_initial_tables.sql  # 初期マイグレーション
└── src/
    ├── app/
    │   ├── (auth)/login/          # ログインページ
    │   ├── dashboard/             # 管理者ダッシュボード
    │   └── attendance/            # 勤怠入力
    ├── components/
    │   ├── ui/                    # shadcn/ui コンポーネント
    │   └── pdf/                   # @react-pdf/renderer レイアウト
    ├── lib/
    │   ├── supabase/
    │   │   ├── client.ts          # ブラウザ用クライアント
    │   │   └── server.ts          # Server Actions用クライアント
    │   └── validations/           # Zod スキーマ
    └── actions/                   # Server Actions
        ├── attendance.ts
        └── auth.ts
```

---

## 注意事項

- `src/lib/supabase/server.ts` の `createClient` は `async` 関数です。呼び出し時は必ず `await createClient()` としてください（Next.js 15以降、`cookies()` が非同期のため）。
- RLS（Row Level Security）が有効なため、テーブルへのアクセスは必ず認証済みユーザーのみに制限されます。ポリシー設定を変更する場合は Supabase ダッシュボードの **Authentication → Policies** から行ってください。    