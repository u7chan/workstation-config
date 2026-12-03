# chezmoi source

このディレクトリはリポジトリ内のchezmoi sourceです。個別の設定issueで管理対象ファイルをここへ追加します。

## Claude Code

Claude Codeの`settings.json` merge fragmentは、設定全体を上書きしないようリポジトリ直下の`claude/settings.json`で管理します。bootstrapはClaude選択時にfragmentの管理対象path（`theme`、`statusLine`、`permissions.defaultMode`、`syncClaudeAiSkills`、`syncClaudeAiPlugins`）だけを既存設定へmergeします。`permissions`は`defaultMode`以外のキー（`allow`など）を保持し、fragmentに無い設定は上書きしません。

status lineは`home/dot_claude/statusline/`（入口の`statusline.sh`と表示を組み立てる`statusline.jq`）をchezmoiの管理対象として配置します。表示には`jq`とNerd Fontのアイコンを使います。旧`~/.claude/statusline.py`はbootstrapが削除します。

## Pi

Piの設定ファイルは`home/dot_pi/`配下でchezmoi管理します。対象は次の4ファイルです。

- `home/dot_pi/agent/keybindings.json`: キーバインド（画像貼り付け`Alt+V`、メッセージキュー復元`Alt+Up`）
- `home/dot_pi/agent/models.json`: openai-codexのモデル別context budgetを`contextWindow`で表現する`modelOverrides`（Piは`~/.pi/config.json`を読まず、`~/.pi/agent/models.json`が正規パス）
- `home/dot_pi/agent/create_web-search.json`: pi-web-access 0.29.0以降が読む`~/.pi/agent/web-search.json`向けに、curatorブラウザを開かない`workflow: "auto-summary"`のデフォルトを`create`属性で配布
- `home/dot_pi/agent/AGENTS.md`: チャット出力のリンク規約をユーザー全体の指示ファイル（`~/.pi/agent/AGENTS.md`）として配布

`create_web-search.json`は`create`属性のため既存ファイルを上書きせず、API keyなどの手動追加は次回`chezmoi apply`でも維持されます。旧`~/.pi/web-search.json`が残っていて新パスにファイルが無い場合だけ、bootstrapが新パスへ移動します（新旧両方がある場合は移行されません）。

`~/.pi/agent/AGENTS.md`では、Issue / PR番号やコミットSHAをマークダウンリンクで示し、リンクのowner / repoはカレントディレクトリのoriginから取る規約を定義します。完全管理のため、ローカルで直接追記した内容は次回`chezmoi apply`でリポジトリの宣言状態へ戻ります。

bootstrapはPi選択時にだけ`WORKSTATION_PI_SELECTED=true`を渡してこれらを配置します。未選択時は`.chezmoiignore`テンプレートが対象外にしたうえで、bootstrapが既存ファイルを削除します。

## Herdr

Herdrの設定は`home/dot_config/herdr/`配下でchezmoi管理します。タブバー右とキーバインドの`config.toml`、およびタブバー用の`scripts/status-*.sh`が対象です。

外部プラグイン本体のclone・buildはworkstation-configの管理外です。`personal` roleはビルド済みプラグインのHerdrへのlink・有効化を管理します（詳細とfresh環境での手順は[Workstation構成ガイド](../docs/workstation.md)の「HerdrとAI CLI」を正とします）。`~/.config/herdr/.secrets`などのトークン・webhookは`.chezmoiignore`で配布対象外にしています（Herdr所有の`~/.config/herdr/plugins/config/`も管理しません）。

## Codex CLI・cagent

Codex CLI本体は`personal`の`update-ai`で導入・更新しますが、設定はchezmoiで管理しません。`home/dot_codex/`は復活させず、既存の`~/.codex/config.toml`やmodel catalog、認証・session・履歴は保持します。Herdrが生成する`~/.codex/hooks.json`と`herdr-agent-state.sh`はHerdrの管理対象です。

cagentはOpenCode 2では使えないため管理対象から外しました。`home/dot_config/cagent/`は削除し、bootstrapが旧`~/.config/cagent/config.yaml`を削除します（miseで導入したCLI本体とその他の`~/.config/cagent/`配下は残ります）。

## 日本語フォント

日本語フォントの優先順は`home/dot_config/fontconfig/fonts.conf`（実配置先`~/.config/fontconfig/fonts.conf`）でchezmoi管理します。WSLの`fonts-wqy-zenhei`が`/etc/fonts/conf.d/64-wqy-zenhei.conf`でgeneric familyの先頭に中国語フォントを挿入するため、Chromium系ツールのCJKフォールバックが中国語字形になります。

この設定はWenQuanYi Zen Heiより前にNoto CJK JPを並べ、LatinはDejaVuのまま残します。prefer先の実体は`base` roleが`fonts-noto-cjk`で導入します（詳細は[Workstation構成ガイド](../docs/workstation.md)の「日本語フォント（CJKフォールバック）」）。

## Playwright CLI

Playwright CLIのグローバル設定は`home/dot_playwright/cli.config.json`（実配置先`~/.playwright/cli.config.json`）でchezmoi管理します。CLIの既定channelはシステムのGoogle Chromeで、このワークステーションには入れていません。`base` roleはChromium for Testingだけを導入するため、既定browserを`chromium`（channel `chrome-for-testing`）に固定し、`--browser`を省略した`playwright-cli open`も導入済みのChromiumで開くようにしています。プロジェクト直下の`.playwright/cli.config.json`はこの設定へ重ねて評価されます。

`~/.playwright/`は設定で、管理するのはこのディレクトリの`cli.config.json`だけです。snapshot等の成果物はCLIが実行ディレクトリ配下の`.playwright-cli/`に書くため、workstation-configは`.gitignore`で除外し、管理しません（`PLAYWRIGHT_MCP_OUTPUT_DIR`で書き先を変えられます）。
