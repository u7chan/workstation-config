# workstation-config

[![CI](https://github.com/u7chan/workstation-config/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/u7chan/workstation-config/actions/workflows/ci.yml)
[![Ubuntu](https://img.shields.io/badge/Ubuntu-26.04-E95420?logo=ubuntu&logoColor=white)](https://ubuntu.com/)
[![Ansible](https://img.shields.io/badge/Ansible-EE0000?logo=ansible&logoColor=white)](https://www.ansible.com/)
[![Bash](https://img.shields.io/badge/Bash-4EAA25?logo=gnubash&logoColor=white)](https://www.gnu.org/software/bash/)
[![Docker](https://img.shields.io/badge/Docker-2496ED?logo=docker&logoColor=white)](https://www.docker.com/)
[![Neovim](https://img.shields.io/badge/Neovim-57A143?logo=neovim&logoColor=white)](https://neovim.io/)

Ubuntu 26.04 WSL2 上の開発環境を、コードで定義し再現可能にするための IaC 構成です。

![workstation-config の構成概要](docs/images/workstation-config-overview.png)

## Tech Stack

| カテゴリ | 使用技術 |
|---|---|
| OS | Ubuntu 26.04 on WSL2 |
| Provisioning | Ansible |
| Dotfiles | chezmoi |
| ランタイム管理 | mise |
| Shell | Bash + Starship |
| コンテナ | Docker CE |
| リモートアクセス | Tailscale |
| エディタ | Neovim |
| ファイルマネージャ | Yazi |
| AI CLI | Antigravity CLI / Claude Code / Codex CLI / OpenCode / Pi / Herdr |
| CI | GitHub Actions + gitleaks + actions.lock |

## Quick start

初回はWindowsホスト側でWSLディストリビューション、Linuxユーザー、GitHub認証を準備してからcloneします。

```bash
git clone https://github.com/u7chan/workstation-config.git
cd workstation-config
./bootstrap
```

個人用roleを含めない環境では、`base`を明示します。

```bash
./bootstrap base
```

## Tools update

`personal`プロファイルでは、AI CLI（Antigravity CLI / Claude Code / Codex CLI / OpenCode / Pi）、agent-harnessのスキル配布、Herdrを手動でまとめて更新できます。処理結果は標準出力・標準エラーへ直接表示され、完了まで同期的に実行されます。

```bash
myupdate
```

更新対象のAI CLIは`personal_ai_tools`で選択します。agent-harnessのスキルはPiに依存せず、`~/.agents/skills`にper-skill linkを置きます。初回は`./bootstrap personal`がpinned releaseを配布し、以後は`myupdate`が`origin/main`を追います。詳細は [Workstation構成ガイド](docs/workstation.md#開発ツールの手動更新) を参照してください。

## Docs

- [Bootstrap前の初期セットアップ](docs/bootstrap-prerequisites.md): WSL作成、ディストリビューション名指定、削除時の注意、GitHub認証、bootstrap前の確認。[WSL本体のバージョンと実行方式](docs/bootstrap-prerequisites.md#wsl本体のバージョンと実行方式)の違いも説明。
- [Workstation構成ガイド](docs/workstation.md): profile、Ansible role、mise、chezmoi、Docker、Neovim、Yazi、AI CLI、開発時の検証。
- [Pi Packages一覧](docs/pi-packages.md): Pi公式Packageの用途、要件、global session scope、privacy boundary、設定所有権、Safe-chain経路、責務境界、検証手順。
- [CLIツールガイド](docs/cli-tools.md): miseで管理するターミナルツールの用途、導入元、基本的な起動方法。
- [個人CLIコマンドガイド](docs/personal-cli.md): Git cleanup、簡易HTTP server、Claude provider launcher、開発ツールの手動更新の早見表と使い方。
- [base / personal の責務分界](docs/roles-boundary.md): 各プロファイルの担当範囲と適用条件。
- [Windows Terminal設定](docs/windows-terminal.md): 設定雛形の意図、WSLディストリビューション名の確認、反映・復元手順。

## Development Checks

ローカルで静的チェックを実行します。

```bash
./tests/static.sh
```

## Secret Management

> [!IMPORTANT]
> secret、認証state、履歴、ログ、cache、マシン固有設定はリポジトリへ保存しません。AI CLI が生成する project-local state（`.agents/` など）も保存しません。
