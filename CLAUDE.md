@AGENTS.md

# n-kintai — NEWGATE 勤怠管理システム

## プロジェクト概要

勤怠管理Webアプリ（社内ツール、ユーザー数50人未満）。
メンバーが現場ごとの勤怠を入力し、管理者が承認・PDF出力する。

## 技術スタック

- **Next.js 16.2** (App Router) + React 19 + TypeScript 5 (strict)
- **Tailwind CSS 4** (`@theme inline` / PostCSS経由)
- **Supabase** (PostgreSQL + Auth + RLS)
- **Zod 4** (バリデーション)
- **@react-pdf/renderer** (作業報告書PDF出力)

## コマンド

```bash
npm run dev      # 開発サーバー (localhost:3000)
npm run build    # プロダクションビルド
npm run lint     # ESLint
```

## アーキテクチャ（3層構成）

```
View層 (app/)              → UIの表示だけ。Server Actionsを呼ぶだけ。DBや計算ロジックは持たない
Actions層 (actions/)       → ビジネスロジックの中心。Zodバリデーション → 計算ロジック → Supabase操作
Supabase層 (lib/supabase/) → DBアクセスのみ。RLSがDB側でアクセス制御を担保
```

- admin専用のAction（ユーザー作成、現場管理、月次締め等）はAction側でもroleチェックを行う
  （RLSはDBを守るが、Actionの実行自体は認証済みなら誰でもPOSTできるため）

## ルート構成

```
src/app/
├── (auth)/                  # 未認証エリア（独自layout）
│   └── login/page.tsx
├── (app)/                   # 認証済みエリア（共通layout: ナビゲーション等）
│   ├── layout.tsx           # 認証チェック + ナビゲーション
│   ├── page.tsx             # ダッシュボード
│   ├── attendance/          # 勤怠入力
│   └── admin/               # 管理者機能（users / sites / closings）
├── layout.tsx
└── globals.css
```

middleware.ts で認証・ロールによるリダイレクト制御を行う。

## ディレクトリ構成（現状）

```
src/
  app/            # ページ・レイアウト (App Router)
  lib/
    supabase/     # Supabaseクライアント (client.ts / server.ts)
supabase/
  migrations/     # SQLマイグレーションファイル
```

今後追加:
- `src/actions/` — Server Actions（テーブル単位でファイル分割）
- `src/components/` — 共有UIコンポーネント（ui/ / pdf/）
- `src/lib/validations/` — Zodスキーマ
- `src/types/` — 型定義（DB行型等）

## パスエイリアス

`@/*` → `./src/*` (tsconfig.json)

## DB テーブル

| テーブル | 用途 |
|----------|------|
| `rounding_units` | 丸め単位マスタ (1/15/30/60分) |
| `users` | ユーザー (role: admin / member) |
| `sites` | 現場マスタ |
| `user_sites` | ユーザー×現場アサイン |
| `attendance_records` | 勤怠レコード (日次) |
| `monthly_closings` | 月次締め管理 (open / closed) |

- 全テーブル RLS 有効。admin は全操作可、member は自分のデータのみ
- `users`, `sites`, `user_sites` は論理削除 (`deleted_at`)
- `updated_at` は全テーブルにトリガーで自動更新

## コーディング規約

- Server Actions 内の Supabase クライアントは **必ず `await createClient()`** で取得する（`cookies()` が非同期のため）
- ブラウザ側は `createBrowserClient()` を使用
- 日本語コメント可。コミットメッセージも日本語可
