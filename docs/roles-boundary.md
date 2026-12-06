# base / personal の責務分界

このドキュメントは、`workstation-config` の2つのプロファイル `base` と `personal` がそれぞれ担当する責務を表形式でまとめたものです。

`personal` は常に `base` を包含します。`base` のみを適用する場合は `./bootstrap base` を、個人用開発環境には引数なしの `./bootstrap`（`personal`）を使用してください。

## 責務分界表

| 責務 | base | personal | 備考 |
|---|---|---|---|
| 対象環境の事前検査（Ubuntu 26.04 / WSL2 / x86_64 / 一般ユーザー / sudo） | 担当 | 担当 | `bootstrap` で Ubuntu 26.04 / WSL2 / x86_64 / 一般ユーザー / sudo を検証。<br>`ansible/playbook.yml` では Ubuntu 26.04 / x86_64 と `workstation_profile` を検証。 |
| Git パッケージ導入 | 担当 | 担当（継承） | `base_apt_packages` |
| Git 共通設定（`init.defaultBranch`, `core.excludesFile`, GitHub URL rewrite） | 担当 | 担当（継承） | `home/modify_dot_gitconfig` |
| Git alias | 担当 | 担当（継承） | 比較的標準的な運用 alias。`home/modify_dot_gitconfig` で管理 |
| Git ユーザー設定（`user.name` / `user.email`） | — | 担当 | `ansible/roles/personal/templates/git_config.j2`。変数 `personal_git_user_name` / `personal_git_user_email` で制御 |
| credential helper / auth state / `safe.directory=*` | — | — | いずれの role も管理しない |
| Ansible profile の選択 | `base` | `personal` | `workstation_profile` extra var で制御 |
| Ubuntu 26.04 WSL2 の systemd 259 回避策 | 担当 | — | `base` role。対象環境（Ubuntu 26.04 WSL2 + systemd 259）のみ適用 |
| ベース APT パッケージ（build-essential, ca-certificates, curl, ffmpeg, git, jq, postgresql-client, wl-clipboard, fonts-noto-cjk） | 担当 | — | `base` role の `base_apt_packages`。`ffmpeg`/`ffprobe` は動画・音声処理用で、APT の `libav*` 共有と Ubuntu の更新経路を優先する。`wl-clipboard` は WSLg の Wayland クリップボード基盤で、Pi の画像貼り付け（`Alt+V`）を WSLInterop 停止時でも成立させる（issue #178）。`fonts-noto-cjk` は Chromium 系の CJK フォールバック先で、`~/.config/fontconfig/fonts.conf` の `prefer` が指す実体。詳細は [workstation.md](workstation.md) の「ffmpeg（動画・音声処理）」「wl-clipboard（WSLgクリップボード）」「日本語フォント（CJKフォールバック）」を参照 |
| 日本語フォントの優先順（`~/.config/fontconfig/fonts.conf`） | 担当 | 担当（継承） | chezmoi 管理（`home/dot_config/fontconfig/fonts.conf`）。`fonts-wqy-zenhei` の `64-wqy-zenhei.conf` が generic family へ挿入する中国語フォントより前に Noto CJK JP を並べ、Chromium 系の CJK フォールバックを日本語字形に固定する。詳細は [workstation.md](workstation.md) の「日本語フォント（CJKフォールバック）」を参照 |
| `~/.local/bin` の作成 | 担当 | — | `base` role |
| chezmoi バイナリの導入 | 担当 | — | `base` role。chezmoi source の適用は `bootstrap` で共通 |
| mise バイナリ・設定・lockfile の導入 | 担当 | — | `base` role。`provisioning/mise/config.toml` / `mise.lock` |
| Safe-chain の導入・更新 | 担当 | — | `base` role。バージョンは `ansible/vars/main.yml` で固定 |
| マシン固有ローカル設定 `~/.config/workstation/shell/local.bash` の雛形 | 担当 | — | `base` role。内容は手動で編集し、Git 管理外 |
| 共通 Bash 初期化（mise, Safe-chain, Starship, ローカル設定読み込み） | 担当 | 担当 | chezmoi 管理の `init.bash`。両プロファイルで有効 |
| mise 管理ツール（Node.js 26.x (LTS), Bun 1.x, uv, ripgrep, fd, gh, ShellCheck, Neovim 0.12.x, Lazygit, Lazydocker, Yazi, Starship, Herdr, Playwright CLI） | 担当 | 担当 | mise は `base` で導入 |
| WSL起動時のHerdrサーバー | 担当 | — | systemdが有効なWSLで`base` roleが`herdr.service`を有効化 |
| AI CLI（Antigravity CLI / Claude Code / Codex CLI / OpenCode / Pi）本体の導入 | — | 担当 | `update-ai` 経由。`personal_ai_tools` で導入するツールを選択可能 |
| Pi Packages（`pi-web-access` / `pi-codex-image-gen` / `@howaboua/pi-codex-conversion` / `@ogulcancelik/pi-session-recall`） | — | 担当 | `personal_ai_tools` に `pi` が含まれる場合だけ、Pi公式Package managerでglobal install/update。`base`では導入しない。詳細は[Pi Packages一覧](pi-packages.md)を参照 |
| agent-harnessのスキル配布 | — | 担当 | `personal` roleがpinned releaseを`~/.agents/skills`へper-skill linkで配布。初回だけbootstrapし、更新は`myupdate`の`dist.sh update`。linkの所有権はコマンドにあり、Ansibleは親ディレクトリと`~/.claude/skills`のsymlinkだけを管理する。Pi未選択でも配布し、`~/.codex/skills`は探索パス測定まで未対応 |
| Herdr integration（Antigravity CLI / Claude Code / Codex CLI / OpenCode / Pi） | — | 担当 | AI CLI導入後にHerdr公式installerで`personal_ai_tools`の選択対象だけを導入・検証。非選択integrationは自動削除しない |
| Herdrローカルプラグイン（`u7chan.file-viewer`） | — | 担当 | 自作plugin。ビルド済みの配置先を`personal_herdr_local_plugins`で宣言し、`personal` roleは`herdr plugin link --enabled`だけを行う（clone・buildはpluginのリポジトリが所有。未ビルドならリンクせず警告して続行）。worktree作成時にroot paneでpiを起動する`u7chan.worktree-pi`は廃止し、ワークツリー作成と最初のエージェント起動はWebコンソール（hwc）が行う。常看板`u7chan.status-board`は廃止し、確認待ち・受付・使用量の表示はWebコンソールへ一本化 |
| AI CLI 設定（Claude Code / OpenCode / Antigravity CLI） | — | 担当 | OpenCode は chezmoi source として配置。`~/.claude/statusline/`（`statusline.sh` と `statusline.jq`）は chezmoi で管理し、`claude/settings.json` の `theme` / `statusLine` / `permissions.defaultMode` / `syncClaudeAiSkills` / `syncClaudeAiPlugins` は `personal` profile かつ Claude 選択時に bootstrap が fragment merge で管理。Antigravity CLI は `antigravity/settings.json` の `permissions.allow` だけを、`personal` profile かつ Antigravity 選択時に bootstrap が `~/.gemini/antigravity-cli/settings.json` へ fragment merge で管理（配列は置き換え。ほかのキーは管理しない） |
| Pi ユーザー設定（`~/.pi/agent/keybindings.json` / `~/.pi/agent/models.json` / `~/.pi/agent/web-search.json` / `~/.pi/agent/AGENTS.md`） | — | 担当 | WSL2/Windows Terminal向けPiキーバインド（画像貼り付け`Alt+V`、メッセージキュー復元`Alt+Up`）、openai-codexのモデル別context budget（`modelOverrides`）、pi-web-accessのcuratorを開かない`workflow: "auto-summary"`デフォルト、チャット出力でIssue / PR番号・コミットSHAをマークダウンリンクにするユーザー全体の指示（`AGENTS.md`）。chezmoiが`home/dot_pi/agent/`配下を管理し（web-search.jsonは`create`属性）、bootstrapは`personal_ai_tools`に`pi`が含まれる場合だけ配置し、未選択・`base`では削除する。web-search.jsonは`create`属性のため、既存ファイル（API keyなどの手動追加）は上書きしない。その他のPiユーザー設定は管理しない |
| 個人 CLI スクリプト（myclaude, gac, gpc, http, http-lan, myupdate） | — | 担当 | `personal` role の `scripts/personal-bin/` |
| 開発ツールの手動更新 | — | 担当 | `myupdate`で選択済みAI CLI、agent-harnessのスキル、mise管理のHerdrを同期更新。再provisioningとも排他 |
| Docker CE の導入 | — | 担当（オプション） | `docker_ce` role。`personal_docker_ce_enabled=false` で無効化可能 |
| Tailscale の導入と `tailscaled` の有効化 | — | 担当（オプション） | `tailscale` role。`personal_tailscale_enabled=false` で無効化可能。tailnet への参加（`tailscale up`）、管理コンソールの設定、Windows 側の WSL 自動起動は管理しない。詳細は [workstation.md](workstation.md) の「Tailscale（personal限定）」を参照 |

Pi本体とPi Packagesは`personal`の`update-ai`がmise管理のNode.js/npmとSafe-chain経由で導入・更新します。`personal_ai_tools`でPiが選択されている場合だけglobal scopeへ導入し、`base`では変更しません。要件、Packageごとの所有権、設定merge、Safe-chain経路、検証手順は[Pi Packages一覧](pi-packages.md)に集約しています。

Codex CLIも`personal_ai_tools`に`codex`が含まれる場合だけ、mise管理のNode.js/npmとSafe-chain経由で`@openai/codex`を導入・更新します。ageゲートとmalware検査は有効なまま、`--ignore-scripts`付きで導入します。`~/.codex/config.toml`やmodel catalogはchezmoiで管理せず、bootstrapでも削除しません。認証・session・履歴もユーザーruntimeとして保持します。

Antigravity CLI（`agy`）も`personal_ai_tools`に`antigravity`が含まれる場合だけ、公式installerで導入し、導入済みなら`agy update`で更新します。installerは既存バイナリがあると何もせず終了するため、再実行では更新できません。CLI内蔵のbackground updaterは`AGY_CLI_DISABLE_AUTO_UPDATE=true`で停止し、更新主体を`update-ai`（`myupdate`）に一本化します。installerが`~/.bashrc`と`~/.profile`へ追記するPATHブロックは`personal` roleが削除し、`~/.gemini/`配下（`antigravity-oauth-token`・会話DB・履歴・agy設定・Herdr生成hook）はユーザーruntimeおよびHerdr所有として管理しません。ただし`~/.gemini/antigravity-cli/settings.json`の`permissions.allow`だけは、bootstrapがリポジトリのfragmentからmergeします。

表の`ripgrep`はPi Package登録ではなく、`base` / `personal`共通のmise管理CLIです。`pi-session-recall`の`session_search`がglobal sessions rootを検索する際の優先backendとして恒久的に利用します。Package側のgrep / Node scan fallbackは維持し、CIの`ubuntu-slim`だけはstatic checkの`command -v rg` / `rg --version`を満たすためworkflowでAPT導入します。したがって、CIのAPT追加はworkstationの責務境界やmiseの導入経路を変更しません。

Pi Packageのsource、要件、設定所有権、Safe-chain経路、責務境界、検証手順は[Pi Packages一覧](pi-packages.md)に集約しています。ここでは`base` / `personal`の導入条件とHerdrとの大まかな境界だけを扱います。

Herdr integrationの生成hook/pluginはHerdrのruntime管理対象であり、chezmoi sourceには追加しません。一方、自作のHerdrプラグインはHerdr生成物ではないため`personal` roleが管理します。対象はファイルビューアの`u7chan.file-viewer`で、`personal` roleが担うのはビルド済みプラグインのリンクと有効化（`herdr plugin link --enabled`）だけです。プラグイン本体のclone・build・配布・リリースは各プラグインのリポジトリが所有します。未ビルドのプラグインはリンクせず、復元に必要なclone先とbuildコマンドを表示してbootstrapを続行します。キーバインドはchezmoi管理の`~/.config/herdr/config.toml`で`prefix+f`（ファイルビューア）を割り当てます。プラグインが使うトークン・webhook（`~/.config/herdr/.secrets`など）とHerdr所有の`~/.config/herdr/plugins/config/`はどちらの管理対象にも含めません。

OpenCodeの`opencode.json`など既存の非機密設定はchezmoiが管理しますが、Herdrが追加するhook/plugin部分はHerdrが所有します。OpenCode 2ではTUIプラグインの登録先が`~/.config/opencode/cli.json`へ変わり、このファイルはchezmoiの管理対象に含めません。Piでは`herdr-agent-state.ts`とPi Packagesを別管理し、互いのファイル・登録を上書きしません。Pi Packagesが所有する登録、conversionのmanaged fragment、`pi-codex-image-gen`の生成画像と任意設定もユーザーruntimeとして扱います。`@ogulcancelik/pi-session-recall`の`~/.pi/agent/sessions/**`と`session-recall.json`もユーザーruntimeであり、global sessionの本文をchezmoiやGitへ取り込みません。Claude Codeでは、Herdrが生成する`~/.claude/settings.json`のhook entriesと`~/.claude/hooks/herdr-agent-state.sh`をHerdrが所有し、bootstrapがfragmentからmergeする`theme` / `statusLine` / `permissions.defaultMode` / `syncClaudeAiSkills` / `syncClaudeAiPlugins`とは管理境界を分けます。認証情報、session、履歴、cache、ログ、生成画像、生成stateはどちらの管理対象にも含めません。

Piユーザー設定でchezmoiが管理する例外は次の4ファイルです。Pi選択時だけ配置し、未選択時にはbootstrapが削除します。

- `~/.pi/agent/keybindings.json`: WSL2/Windows Terminal向けキーバインド（画像貼り付け`Alt+V`・メッセージキュー復元`Alt+Up`）
- `~/.pi/agent/models.json`: openai-codexのモデル別context budget（Astra / Sol / Terraは約240Kでcompact、Lunaは最大windowを許可。設計原則は[ai-model-context-budget.md](ai-model-context-budget.md)）
- `~/.pi/agent/web-search.json`: pi-web-accessのcurator/workflow設定（0.29.0以降の正規パス。非機密デフォルト`workflow: "auto-summary"`を`create`属性で配布し、既存ファイルは上書きしないため、API keyなどの手動追加はユーザーruntimeとして維持）
- `~/.pi/agent/AGENTS.md`: チャット出力でIssue / PR番号・コミットSHAをマークダウンリンクとして示すユーザー全体の指示（リンクのowner / repoはカレントディレクトリのoriginから取得）

## 補足

- `base` role の tasks は責務ごとに `systemd_workaround.yml` / `apt.yml` / `toolchain.yml` / `mise_tools.yml` / `shell.yml` / `safe_chain.yml` / `herdr_service.yml` へ分割され、`personal` role の tasks は `git.yml` / `update_ai.yml` / `antigravity.yml` / `agent_harness.yml` / `herdr_integration.yml` / `herdr_plugins.yml` / `personal_cli.yml` へ分割されています。各 `main.yml` は `import_tasks` でこれらを読み込みます。移行用タスク（APT版`gh`の除去、Bun global Safe-chainの撤去、`clp`の旧名削除）は、全管理対象環境で適用済みかつ不要物の不存在を確認できたため撤去済みです。残骸が再発した場合は手動で除去します。mise関連の環境変数（`MISE_CONFIG_FILE` / mise shims を含む `PATH`）は各roleの `vars/main.yml` へ集約し、`MISE_CONFIG_FILE` は共通 env（base: `base_mise_env`、personal: `personal_mise_env`）に一度だけ定義して、locked install 用・Herdr integration 用の env は `combine` で組み立てます（base: `base_mise_path` / `base_mise_locked_env`、personal: `personal_mise_locked_env` / `personal_mise_path` / `personal_herdr_env`）。
- `base` に含まれない責務は `personal` にも含まれません。`personal` は `base` を包含するため、`personal` プロファイルでは上表の `base` 列が「担当」の項目もすべて適用されます。
- `personal_ai_tools` の許可リスト（`antigravity` / `claude` / `codex` / `opencode` / `pi`）の正本は `ansible/roles/personal/defaults/main.yml` です。この集合はshell側でも検証・展開されるため、`bootstrap` の `WORKSTATION_PERSONAL_AI_TOOLS` 検証、`ansible/roles/personal/tasks/update_ai.yml` のassert、`scripts/update-ai` のCLIフラグ、`scripts/personal-bin/myupdate` の設定検証と同期して保守します。許可リストを変更する場合はこれら5箇所を同一コミットで更新してください。`myupdate` は生成された `myupdate.conf` を独自に検証するため、1箇所でも更新漏れがあると導入経路ごとに許可集合が分岐します。
- 将来的に work プロファイルを追加する場合は `personal` を継承し、`user.name` / `user.email` を上書きする想定です。
- Docker CE は `personal` の任意roleです。`personal` 適用時も `--extra-vars personal_docker_ce_enabled=false` で導入をスキップできます。
- `base` では Docker repository、package、service、group を一切変更しません。
- Tailscale も `personal` の任意roleです。`personal` 適用時も `--extra-vars personal_tailscale_enabled=false` で導入をスキップできます。`base` では Tailscale の repository、package、service を一切変更しません。
- AI CLI 設定ファイルは chezmoi source として存在するため、`base` プロファイル適用時もディスク上に配置されますが、AI CLI 本体は `personal` でのみ導入されるため、これらの設定が機能するのは `personal` プロファイルです。
