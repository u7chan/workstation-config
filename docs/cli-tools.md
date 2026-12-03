# CLIツールガイド

このリポジトリでは、次のターミナルツールをmiseで管理します。`base`と`personal`のどちらのプロファイルにも導入され、`./bootstrap`または`./bootstrap base`で利用可能になります。

バージョンは`provisioning/mise/mise.lock`に固定します。更新時は[Workstation構成ガイド](workstation.md#miseの管理範囲)の手順でlockfileを更新してください。

| ツール | 用途 | 起動 | 導入元 |
|---|---|---|---|
| [Lazygit](https://github.com/jesseduffield/lazygit) | Git操作用のターミナルUI | `lazygit` | `jesseduffield/lazygit` |
| [Lazydocker](https://github.com/jesseduffield/lazydocker) | Docker resourceを操作・確認するターミナルUI | `lazydocker` | `jesseduffield/lazydocker` |
| [Herdr](https://github.com/ogulcancelik/herdr) | terminal上でAgentを多重化するCLI | `herdr` | `ogulcancelik/herdr` |
| [Yazi](https://github.com/sxyazi/yazi) | 非同期I/Oベースのファイルマネージャ | `yazi` | `sxyazi/yazi` |
| [Starship](https://github.com/starship/starship) | シェルプロンプト | Bash起動時に自動で有効化 | `starship/starship` |
| [Playwright CLI](https://github.com/microsoft/playwright-cli) | coding agent向けのブラウザ自動化CLI | `playwright-cli --help` | `npm:@playwright/cli` |
| [fzf](https://github.com/junegunn/fzf) | インタラクティブな曖昧検索 | `fzf` | `junegunn/fzf` |
| [zoxide](https://github.com/ajeetdsouza/zoxide) | 頻繁に使うディレクトリへの高速ジャンプ（fzf連携） | `z <query>`, `zi` | `ajeetdsouza/zoxide` |
| [ShellCheck](https://www.shellcheck.net/) | Bashスクリプトの静的検査（`./tests/static.sh`のlint stage） | `shellcheck <script>` | `koalaman/shellcheck` |

## Playwright CLI

Playwright CLI用のChromiumは、provision時にCLIが要求するrevisionに合わせて導入します。導入後やCLI更新後は、次の実ブラウザsmokeで動作を確認してください。

```bash
./tests/playwright-cli-smoke.sh
```

このワークステーションにはシステムのGoogle Chromeを入れず、Chromium for Testingだけを導入します。Playwright CLIの既定は`chrome`channel（システムのGoogle Chrome）なので、既定のまま`--browser`を省略すると`Chromium distribution 'chrome' is not found`で失敗します。この差を埋めるため、`~/.playwright/cli.config.json`（chezmoi管理、sourceは`home/dot_playwright/cli.config.json`）で既定browserを`chromium`（channel `chrome-for-testing`）に固定しています。`--browser`を省略しても、`--browser=chromium`と同じく導入済みのChromiumで開きます。

手動で`mise upgrade`を実行した場合は、次回のsmokeでブラウザrevisionのずれや不足を検知します。smokeは`--browser=chromium`の経路と、`--browser`を省略した経路の両方で`about:blank`をheadless openします。省略した経路はカレントディレクトリの`.playwright/cli.config.json`に影響されないよう、プロジェクト設定のない一時ディレクトリで実行します。

smokeが失敗した場合は、原因別に復旧します。ブラウザのrevisionずれや不足なら再同期します。

```bash
playwright-cli install-browser chromium
./tests/playwright-cli-smoke.sh
```

`a plain open failed`の場合は、グローバル設定が未反映です。`./bootstrap`はprofile全体（既定は`personal`）を適用するため、この復旧では使いません。リポジトリのルートで対象ファイルだけをchezmoiで配布してからsmokeを再実行します。

```bash
mkdir -p ~/.playwright
chezmoi apply --source "$PWD/home" --no-tty --force ~/.playwright/cli.config.json
./tests/playwright-cli-smoke.sh
```

## Git操作

Git操作には`lazygit`を使います。

```bash
lazygit
```

## Docker

Docker CEを導入した`personal`プロファイルでは、Docker daemonが利用可能な状態で`lazydocker`を起動します。

初回の`personal`適用でユーザーが`docker` groupへ追加された場合は、現在のWSL sessionには反映されません。該当するWSL sessionをすべて終了して再接続してから、`lazydocker`を起動してください。

```bash
lazydocker
```

Docker CEを無効化した`personal`構成や`base`プロファイルでもbinaryは導入されますが、Docker daemonの導入・起動は行いません。

## ディレクトリ移動の高速化

`zoxide`は`cd`の履歴を自動学習し、よく使うディレクトリへ高速にジャンプします。

```bash
z workspace   # 履歴から "workspace" にマッチするディレクトリへジャンプ
zi            # fzfでインタラクティブに選択
```

Bash初期化時に`zoxide init bash`を実行しており、`z` / `zi` コマンドが使えます。シェルの`cd`を使い続けることで自動的に履歴が蓄積されます。

### Yaziの`Z`キーとの連携

Yazi内で`Z`を押すとzoxideの履歴一覧からディレクトリを選んでジャンプできます。ただし**zoxideの履歴が空だと「No directory history found」エラーになります**。初回はシェルでいくつか`cd`して履歴をためるか、手動で登録してください。

```bash
zoxide add ~/workspace
zoxide add ~/.config
```

その後Yaziを再起動すれば`Z`が使えるようになります。

## 設定の管理

- YaziとStarshipの設定はchezmoiで管理します。詳細は[Workstation構成ガイド](workstation.md#yazi)を参照してください。
- LazygitとLazydockerのユーザー設定は、必要になった時点で各ツールの公式ドキュメントを確認してください。Herdrについては、現在非機密設定だけをchezmoiで管理しています。
- 認証情報、履歴、cache、runtime stateはリポジトリで管理しません。
