# workstation-config

Ubuntu 26.04 WSL2 上の開発環境をコードで定義し、再現可能にするための IaC リポジトリです。

## TechStack

- OS: Ubuntu 26.04 on WSL2
- Provisioning: Ansible
- Dotfiles: chezmoi
- ランタイム管理: mise
- Shell: Bash + Starship
- コンテナ: Docker CE
- リモートアクセス: Tailscale
- エディタ: Neovim
- ファイルマネージャ: Yazi
- AI CLI: Antigravity CLI / Claude Code / Codex CLI / OpenCode / Pi / Herdr
- CI: GitHub Actions + gitleaks

## Rules

- `main` への直pushは禁止。必ずブランチを作成してPRを出す。
- ブランチ名は小文字のkebab-case（例: `update/herdr-config`）。
- コミットメッセージはprefixをつけて英語で記述する（例: `feat(herdr): add custom keybindings`）。
- PRは日本語で書き、以下のセクションを含める:
  - `## Issues`
  - `## Why`
  - `## Summary`
  - `## Changes`
  - `## Verification`
- `## Issues` セクションには `- close: #123` のようにcloseキーワードを付け、マージ時にIssueが自動クローズされるようにする（`- #123` のみでは自動クローズされない）
- PR本文のセクション内の項目はハイフンリスト（`- ` プレフィックス）で記述する
- PRのフィードバックに対応したら、必ず当該コメントに返信する。インラインコメントでない場合は `Re: ` をつけて全体コメントで返信する。

## References

- [README.md](README.md): プロジェクト概要の確認時
- [docs/bootstrap-prerequisites.md](docs/bootstrap-prerequisites.md): WSL作成、ユーザー作成、GitHub認証、clone前の手順が必要なとき
- [docs/workstation.md](docs/workstation.md): profile、Ansible role、各種ツール、検証の詳細が必要なとき
- [docs/ai-model-context-budget.md](docs/ai-model-context-budget.md): AIモデルのcontext上限・compact閾値・利用枠/コスト方針を変更するとき
- [docs/ai-usage-quota.md](docs/ai-usage-quota.md): Codex（ChatGPT Plus）/ OpenCode Go の使用量がどこから来るか、手元で確認するとき
- [docs/roles-boundary.md](docs/roles-boundary.md): `base` / `personal` の責務分界を確認するとき
- [home/README.md](home/README.md): chezmoi source ディレクトリを説明するとき
