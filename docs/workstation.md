# Workstation構成ガイド

Ubuntu 26.04 WSL2 上の開発環境を、コードで定義し再現可能にするための IaC 構成です。

## 手動で準備するもの

bootstrapは次の作業を自動化しません。

1. WSLディストリビューションと一般ユーザーの作成
2. `git`と`gh`の導入
3. `gh auth login`によるGitHub HTTPS認証
4. このprivateリポジトリのclone

具体的なコマンドは[初期セットアップ手順](bootstrap-prerequisites.md)を参照してください。

secret、認証state、履歴、ログ、cache、マシン固有設定はリポジトリへ保存しません。

## Bootstrap

個人開発環境には、引数なしで`personal`プロファイルを適用します。

```bash
./bootstrap
```

個人用roleを含めない環境では、必ず`base`を明示します。

```bash
./bootstrap base
```

`personal`は常に`base`を包含します。Ansibleの`base` roleはmiseの設定をtrustした後、Herdrだけを最新版へ解決し、残りのツールをlockfile固定で導入します。続いて`personal` roleが選択済みAI CLIを更新し、AI CLIの設定ディレクトリを準備してからHerdr公式integrationを導入・検証します。

その後、bootstrapはchezmoiを適用し、AI CLI設定ディレクトリのmode 0700を再適用します。Piが選択されている場合だけchezmoiがPi設定を配置します。WSL2/Windows Terminal向けキーバインド（画像貼り付け`Alt+V`、メッセージキュー復元`Alt+Up`）は`~/.pi/agent/keybindings.json`へ、openai-codexのモデル別context budget（コンパクション費用対策）の`modelOverrides`は`~/.pi/agent/models.json`へ展開します。pi-web-accessのcuratorブラウザを開かない`workflow: "auto-summary"`デフォルトは`~/.pi/agent/web-search.json`へ`create`属性で配布します（既存ファイルは上書きせず、API keyなどの手動追加は維持）。Piが未選択の場合はbootstrapがこれらを削除します。

Claudeが選択されている場合だけ、リポジトリ直下のfragment（`theme`、`statusLine`、`permissions.defaultMode`、`syncClaudeAiSkills`、`syncClaudeAiPlugins`）を`~/.claude/settings.json`へpath単位でmergeします。Antigravity CLIが選択されている場合も同様に、`antigravity/settings.json`の`permissions.allow`だけを`~/.gemini/antigravity-cli/settings.json`へpath単位でmergeします。そのあと`mise install`を再実行します。

`personal`では任意roleとしてDocker CEも既定で導入します。Dockerを導入しない`personal`構成はAnsibleを直接実行し、`personal_docker_ce_enabled=false`を指定してください。`base`ではDocker repository、package、service、groupのいずれも変更しません。

同じく任意roleとして、Tailscaleも`personal`で既定導入します。導入しない構成は`personal_tailscale_enabled=false`を指定してください。`base`ではTailscaleのrepository、package、serviceのいずれも変更しません。tailnetへの参加は手動です。詳細は[Tailscale（personal限定）](#tailscalepersonal限定)を参照してください。

AI CLIをsubset化する場合は、`WORKSTATION_PERSONAL_AI_TOOLS`へカンマ区切りで指定します。未指定時は5種類すべてを対象にし、空文字を指定するとpersonal AI CLIの更新・integration導入を無効化します。

```bash
WORKSTATION_PERSONAL_AI_TOOLS=opencode,pi ./bootstrap personal
WORKSTATION_PERSONAL_AI_TOOLS= ./bootstrap personal
```

bootstrapはchezmoi管理対象をリポジトリの宣言状態へ非対話で整えます。管理対象ファイルのローカル変更は上書きしますが、secret、認証state、`~/.config/workstation/shell/local.bash`などの管理対象外ファイルは変更しません。

bootstrapは次の条件を事前検査します。

- Ubuntu 26.04
- WSL2（[WSL本体のバージョンと実行方式](bootstrap-prerequisites.md#wsl本体のバージョンと実行方式)は別）
- root以外の一般ユーザー
- sudoを利用可能
- `base`または`personal`プロファイル

AnsibleはUbuntuのAPT版`ansible-core`を使用し、OS Pythonへpipで導入しません。

### Ubuntu 26.04 WSLのsystemd user session回避策

Ubuntu 26.04 WSL2のsystemd 259では、一度終了した`user@1000.service`が再起動できない問題を[#25](https://github.com/u7chan/workstation-config/issues/25)で確認し、`DelegateSubgroup=init.scope`を解除する回避策を導入しました。`base` roleは対象環境に限り`/etc/systemd/system/user@.service.d/wsl-cgroup-workaround.conf`を配置し、`DelegateSubgroup`を解除します。Ubuntu 24.04および非WSL環境には適用しません。

上流の[WSL Issue #40593](https://github.com/microsoft/WSL/issues/40593)では、複数distroのsystemdが同じcgroup namespaceを共有することで衝突する事例も報告されています。[PR #41512](https://github.com/microsoft/WSL/pull/41512)はnamespace分離を導入し、2.9.13に収録されました。3.0.1にはその後続修正が含まれます。分離は`.wslconfig`の`[wsl2] isolateDistroCgroup`に依存し、[3.0.1の既定値はtrue](https://github.com/microsoft/WSL/blob/3.0.1/src/windows/common/WslCoreConfig.h)です。ただし、この修正が#25の原因まで解消したとは断定していません。

**回避策は維持します。** 一時的な設定ですが、WSL本体3.xという版番号だけでは撤去しません。不要と判断できた場合も、対象バージョン・isolation設定などの条件を明記した後続Issueで、Ansibleの配置条件・既存drop-inの削除・テストの変更を設計します。

#### WSL本体3.0.1での検証結果（2026-10-03）

[#197の検証コメント](https://github.com/u7chan/workstation-config/issues/197#issuecomment-5955950067)をもとに記録しています。Windowsホスト側のCodexAppがPowerShellから専用distroを操作し、日常利用中のdistroの設定変更・停止、ホストのisolation設定変更は行っていません。

| 項目 | 検証条件 |
|---|---|
| WSL本体／実行方式 | `3.0.1.0` ／ WSL2（`wsl --list --verbose`のVERSION=2） |
| カーネル | `wsl --version`: `6.18.40.1-1`、`uname -r`: `6.18.40.1-microsoft-standard-WSL2` |
| Ubuntu／systemdパッケージ | `26.04.1 LTS` ／ `259.5-0ubuntu3.4` |
| ユーザー／boot設定 | 両専用distroともUID/GID=1000、`Linger=no`、`systemd=true`、`initTimeout`の明示値なし |
| isolation | ホストに明示値なし。上記バージョンの既定値true。共存10組すべてでPID1のcgroup namespace IDが異なることを確認 |
| 対象ソース | `c181ce68bb25e9f7e0094e930e8e58908001b3fd`の`ansible/roles/base/tasks/systemd_workaround.yml` |

同じAnsibleタスクを両専用distroへ適用し、対象drop-inだけを退避・復元して比較しました。回避策ありの実効設定は`DelegateSubgroup=`（空）、なしは`DelegateSubgroup=init.scope`です。次の「成功」は、一般ユーザーでuser managerが`active`かつ`running`になったことを指します。

| 条件 | 回避策あり | 回避策なし |
|---|---|---|
| 作成直後の初回一般ユーザー起動 | 未適用 | 両方成功 |
| 専用peer停止中のprimary起動、primaryのterminate・再起動 | 成功 | 成功 |
| primary→peer、peer→primaryの順次起動 | 両方成功 | 両方成功 |
| 両ランチャーをほぼ同時に開始（各3回） | すべて成功 | すべて成功 |
| `loginctl terminate-user tester`後の単純なWSL再接続 | inactive、user busなし | inactive、user busなし |
| 停止確認後、`/bin/login -f tester`で新しいPAMセッションを生成（各3回） | すべて成功 | すべて成功 |

強制終了後の単純なWSL再接続では、両条件でuser managerが`inactive/dead`でした。この試行のunitログにcgroupの`Device or resource busy`はなく、新しいPAMセッションを作ると起動しました。セッションが再作成されないことが原因候補ですが、観測とコードからの推論であり、WSL側の修正を検証した結果ではありません。**単純なWSL再接続と新しいPAMログインは区別して記録します。**

日常distroは常時稼働していたため、専用peer停止中でもホスト全体の単一distro条件ではありません。同時起動もランチャーを続けて開始したもので、内部初期化の厳密な同期は保証しません。namespaceの比較は同時に稼働しているPID1のIDで行い、停止をまたいだIDや、両方で`0::/init.scope`となった`/proc/1/cgroup`の文字列だけでは分離を判定していません。

旧WSL版、isolation無効、ホストVMの完全停止からの起動、異なるUID・Linger・systemdパッチ版、Dockerコンテナ起動・画像貼り付け・AI CLIなどの全体smokeは未検証です。専用distroでは既存の`wsl-workaround`・`links`静的検査が成功しましたが、`./tests/static.sh`と`./tests/wsl-restart-smoke.sh`の全体は未実行です。`./bootstrap base`は初回に完了メッセージへ到達したものの、補助スクリプトの終了記録でエラーがあり、再実行も`Resolve installed Herdr binary`で失敗したため、全体の正常終了・冪等性は成功扱いにしません。この導入上の別件とWSL本体3.x・回避策との因果関係も未確定です。根拠が不足しているため、現行Ansibleの適用条件と運用環境の回避策を維持します。

#### 再検証の進め方

Windowsホスト側のCodexAppなどから対象名を指定して操作します。検証対象を停止しても担当エージェント自身が終了しない構成にしてください。

1. 人間が既存distro名を確認し、[初期セットアップ手順](bootstrap-prerequisites.md)に従って`wsl --install Ubuntu-26.04 --name workstation-test-ubuntu26`で専用distroを作成します。複数distroの比較には別名の専用peerも用意し、初回ユーザー作成・リポジトリ取得を行います。日常環境と同じUIDを使う条件や`Linger`値を記録します。
2. user managerの比較には`./bootstrap base`、または同じsystemd回避タスクの最小適用で足ります。personalのAI CLI・Herdr integrationは必須ではありません。導入失敗とuser managerの結果は区別します。
3. 専用distroの対象drop-inだけを退避・復元し、`sudo systemctl daemon-reload`後に実効設定を確認します。回避策なしの比較中にbootstrapを再実行するとdrop-inが再配置されるため、実行しません。
4. 初回起動・ユーザーセッション終了後・対象distro再起動後・複数distroの順次／同時起動を比較します。再起動は`wsl --terminate <検証用distro名>`の後、`wsl --list --verbose`でStoppedを確認してから行います。終了に問題がある場合は専用distroの`[boot] initTimeout`とログも記録し、cgroup問題と混同しません（[上流Issue #41596](https://github.com/microsoft/WSL/issues/41596)）。
5. セッション終了は専用distroの全ユーザーシェル・GUIを閉じ、必要ならそのrootセッションから`loginctl terminate-user <検証ユーザー>`を実行します。user managerの停止を確認した後、単純なWSL再接続と、rootからの`/bin/login -f <検証ユーザー>`による新しいPAMログインを別々に確認します。
6. 各一般ユーザーセッションで次を確認します。失敗時はunitログの必要な行だけを記録します。

   ```bash
   systemctl is-active "user@$(id -u).service"
   systemctl --user is-system-running
   systemctl show "user@$(id -u).service" -p DropInPaths -p DelegateSubgroup
   loginctl show-user "$USER" -p Linger
   readlink /proc/1/ns/cgroup
   cat /proc/1/cgroup
   journalctl -b -u "user@$(id -u).service"
   ```

7. 比較後はdrop-inと一時sudo設定を元に戻します。成果物を退避し、人間が対象名とデータの有無を確認してから`wsl --unregister <検証用distro名>`で専用distroだけを削除します。

日常利用中のdistroへの強制ログアウト・設定変更・停止、`wsl --shutdown`、WSL本体のダウングレード、ホストのisolation設定変更は行いません。実施できない再現経路は未検証として記録し、回避策を維持します。

`personal`相当のCLI・PATH・integrationを準備した環境では、対象distro再起動後に次の全体smokeも実行します。`base`のみの場合は上記user manager検査と区別し、全体smoke未実行を成功と扱いません。

```bash
./tests/wsl-restart-smoke.sh
```

### WSLのbinfmtエラーとWindows interop

WSLの[PR #40621](https://github.com/microsoft/WSL/pull/40621)は、別distro終了時のbinfmt登録の一括消去を防ぐため、`/proc/sys/fs/binfmt_misc/status`をread-onlyで保護します。これは個別の登録・解除を妨げるものではありません。systemd-binfmtのflushはこの保護により失敗することがあり、[上流Issue #41226](https://github.com/microsoft/WSL/issues/41226)でも、機能に影響がなければ無視してよいと説明されています。

上記の専用distroでは`systemd-binfmt.service`がfailed、システム全体がdegradedでも、`WSLInterop`と既存の`python3.14`登録はenabledでした。statusは`tmpfs ro,mode=755`で、通常比較26観測とPAM追加6観測すべてで`cmd.exe /d /c ver`が成功しました。すべてのbinfmt用途の正常性を確認したわけではありません。

状態を切り分けるときは、登録やクリップボードを変更しない次の確認を行います。

```bash
systemctl status systemd-binfmt.service --no-pager
journalctl -b -u systemd-binfmt.service
findmnt -T /proc/sys/fs/binfmt_misc/status
cat /proc/sys/fs/binfmt_misc/WSLInterop
cmd.exe /d /c ver
```

必要に応じて`/usr/lib/binfmt.d/*.conf`と対応する既存登録も照合します。`degraded`だけでWindows interopの喪失と判断せず、機能が動いている場合はserviceのmask・無効化、失敗状態のreset、binfmt登録の追加・削除を対処として行いません。登録消失による`Exec format error`は別の症状です。クリップボードへの影響と代替経路は[wl-clipboard（WSLgクリップボード）](#wl-clipboardwslgクリップボード)を参照してください。

## 構成

```text
.
|-- bootstrap             # 単一の実行入口
|-- ansible/              # OS基盤とプロファイル別role
|-- home/                 # chezmoi source
|-- provisioning/         # bootstrapが$HOMEへ配置する設定の配布元（mise設定など）
|-- scripts/              # AI CLI更新スクリプトと個人CLI
|-- claude/               # Claude Code設定のfragment
|-- antigravity/          # Antigravity CLI設定のfragment
|-- docs/                 # ガイド類
`-- tests/                # bootstrap基盤の検証
```

## 再実行

処理が中断した場合も、同じbootstrapコマンドを再実行できます。2回目はAnsibleの変更とchezmoiの差分が0になることを検証対象とします。

## Docker CE（personal限定）

`personal`のDocker roleはDocker公式stable APT repositoryからDocker CE、CLI、containerd、Buildx、Compose pluginを導入し、`docker.service`と`containerd.service`をsystemdで有効化します。Docker Desktop連携とrootless Dockerは使用せず、versionは固定しません。

初回適用で現在のユーザーが`docker` groupへ追加された場合、groupを現在のsessionへ反映するため、該当するWSL sessionをすべて終了して再接続してください。その後、sudoを使わずに次を実行します。smoke testが作成したcontainerやCompose resourceは終了時に削除されます。

```bash
./tests/docker-smoke.sh
```

このtestはlocalの`default` Docker context、service状態、`docker info`、Buildx、Compose、およびsmoke containerを検証します。

## Tailscale（personal限定）

`personal`のTailscale roleはTailscale公式stable APT repositoryから`tailscale`を導入し、`tailscaled.service`をsystemdで有効化します。versionは固定しません。目的は、このWSLをtailnetの独立したノードにして、スマホなど別端末からTailscale SSHで入れるようにすることです。WindowsホストのTailscaleとは別ノードとして扱うため、ホスト側のTailscaleが止まっていても動作します。

鍵とrepositoryの定義は、Tailscale公式の手順と同じkeyringのパス（`/usr/share/keyrings/tailscale-archive-keyring.gpg`）とrepository行にしています。公式の手順で導入済みの環境に適用しても、既存の設定を再利用します。同じrepositoryを別の鍵パスで二重に登録すると、APTがsourceを読めなくなるためです。

tailnetへの参加には対話ログイン（またはauth key）が必要です。auth keyをリポジトリへ置かないよう、roleは`tailscale up`を実行しません。導入後に一度だけ、次を実行してください。`NODE_NAME`は、WSL用に決めたノード名（例: PC名に`-wsl`を付けた名前）へ置き換えます。置き換えずに実行すると、意図しない名前で参加します。

```bash
sudo tailscale up --ssh --hostname=NODE_NAME --accept-dns=false
```

- `--ssh`: Tailscale SSHを有効にします。sshdとSSH鍵は使わず、tailnetのIDとACLで認証します。
- `--hostname`: WindowsホストとWSLのホスト名が同じ場合、tailnet上でどちらか一方に`-1`のような接尾辞が付くため、WSL用の名前を明示します。
- `--accept-dns=false`: TailscaleのDNS設定をWSLへ反映しません。WSLの名前解決は従来どおりWindows側に任せます。

Tailscale管理コンソール側の設定はリポジトリの管理外です。

- このノードのkey expiryを無効にします。期限が切れると再ログインが必要になり、再起動後の無人運用で接続できなくなります。
- ACLで、接続元（スマホなど）からこのノードへのSSHだけを許可し、Tailscale SSHのルールも設定します。ルールが`check`の場合は、一定時間ごとにブラウザでの再認証が求められます。

スマホでは、Tailscaleアプリでtailnetに参加し、SSHアプリからWSLのLinuxユーザーで接続します。ホストには、上で付けた`NODE_NAME`（MagicDNS名）またはTailscale IPを指定します。認証はTailscaleが担うため、SSHアプリへパスワードや鍵を登録しない構成です。この認証方式（none認証）に対応しないアプリでは接続できないことがあります。その場合に使うOpenSSH構成は、このリポジトリではまだ提供していません。

### PC再起動後の自動起動

WSLの起動はWindows側の責務で、Ansibleの管理外です。`tailscaled`はsystemdのsystem serviceなので、ディストロが起動すればtailnetへ自動で復帰します。Windowsのタスクスケジューラで、ログオン時に次を実行するタスクを登録してください。

```text
wsl.exe -d <distro-name> --exec /bin/true
```

- ログオントリガーのため、再起動後にWindowsへログオンするまで接続できません。ロック画面の段階から接続できるようにする構成は未検証です。
- ノートPCでは、タスクの既定設定がバッテリー駆動中の開始を許可しません。バッテリー駆動でも開始するよう変更してください。
- ターミナルをすべて閉じた状態でディストロが起動し続けるかは、環境で確認してください。`wsl --shutdown`の後にタスクを実行し、数分後に`wsl -l --running`で`Running`のままか確かめます。止まる場合は、コマンドを`--exec /bin/sleep infinity`に変え、タスクの実行時間制限を無制限にします。

導入状態は、sudoを使わずに次で確認できます。tailnetへ未参加の場合は、参加手順を表示しますが失敗にはしません。

```bash
./tests/tailscale-smoke.sh
```

## PostgreSQLクライアント（psql）

PostgreSQLサーバーやdaemonは導入せず、クライアントのみをAPTの`postgresql-client`パッケージで`base`プロファイルに導入します。miseのtool定義やlockfileには追加しません。バージョンはUbuntu 26.04のAPT repositoryが提供する版に従います。

接続情報や認証情報（`.pgpass`など）は管理対象外です。導入後は次で確認できます。

```bash
psql --version
./tests/psql-smoke.sh
```

## ffmpeg（動画・音声処理）

動画・音声の変換はAPTの`ffmpeg`パッケージで`base`プロファイルに導入します。`ffmpeg`と`ffprobe`が利用でき、バージョンはUbuntu 26.04のAPT repositoryが提供する版に従います。miseのtool定義やlockfileには追加しません。

miseのconda backend（`conda:ffmpeg`）は使いません。conda環境一式を`~/.local/share/mise`へ複製するため、手動導入した`conda:ffmpeg@9.0.2`では約650MiBを消費しました。APTのビルドは`libav*`を共有ライブラリとして使い、codecもUbuntuの更新経路に乗ります。libx264を含む主要なcodecは有効です。

`mise use -g conda:ffmpeg`のように手動で導入しても、`~/.config/mise/config.toml`はbootstrapがリポジトリの宣言で上書きするため、次回以降は`No version is set`で失敗するshimが残り、APT版を隠します。手動導入を削除してから確認してください。`mise reshim`でshimを削除してもbashのコマンドハッシュは残るため、`hash -r`で破棄してから解決先を確認します。

```bash
mise uninstall conda:ffmpeg
mise reshim
hash -r
command -v ffmpeg   # /usr/bin/ffmpeg
./tests/ffmpeg-smoke.sh
```

## wl-clipboard（WSLgクリップボード）

Piの画像貼り付け（`Alt+V`）はクリップボードを`wl-paste`（Wayland）→`xclip`（X11）→`powershell.exe`（WSL interop）の順で読み取ります。WSLgが有効なWSL2では、Windows側のスクリーンショット（`Win+Shift+S`）がWSLgのクリップボードbridge経由でWayland側には`image/bmp`として見え、Piが内部でPNGへ変換して添付します。

このため`wl-clipboard`を`base_apt_packages`に追加しています（issue #178）。従来は`wl-paste`も`xclip`も未導入のため、クリップボード読み取りがWSL interop経由の`powershell.exe`に依存し、binfmt_miscの登録消失（`Exec format error`）で`Alt+V`の画像貼り付けが無言で失敗していました。`wl-clipboard`を導入すると`wl-paste`が先に成功するため、WSLInteropが停止していても画像を読み取れます。失敗モードがほぼ直交する（WSLg停止 vs interop喪失）ため、実質的な二重化です。副次効果としてPiのテキスト貼り付けや`/copy`（`wl-copy`経路）も安定化します。なお`.wslconfig`でWSLgを無効化すると本経路は使えません。

導入後は次で確認できます。

```bash
wl-paste --list-types
./tests/wl-clipboard-smoke.sh
```

`Win+Shift+S`でスクリーンショットを撮った直後に`wl-paste --list-types`へ`image/bmp`（または`image/png`）が含まれていれば、Piの`Alt+V`で画像を貼り付けられます。WSLInterop停止状態（`powershell.exe`が`Exec format error`になる状態）でも同じく有効です。

`systemd-binfmt.service`のfailedやシステム全体のdegradedは、必ずしも登録消失を意味しません。[WSLのbinfmtエラーとWindows interop](#wslのbinfmtエラーとwindows-interop)の手順で、Windows実行ファイルの実行可否と登録状態を切り分けてください。

## 日本語フォント（CJKフォールバック）

WSLに`fonts-wqy-zenhei`が入っていると、その`/etc/fonts/conf.d/64-wqy-zenhei.conf`が`serif` / `sans-serif` / `monospace`の`prefer`へ中国語フォントWenQuanYi Zen Heiを挿入します。WenQuanYi Zen Heiは`ja`をサポート対象として宣言しているため、Chromium系ツール（playwright-cli、Chrome、Electron）のCJKフォールバックが中国語字形になり、「置換先」の`置`などが日本語と異なる字形で描画されます。

この環境のChrome for Testing 152では、`lang=ja`を条件にしたfontconfigルール（`70-fonts-noto-cjk.conf`と同じ書き方）がCJKフォールバックに効きませんでした。Skiaのfontconfig backendにはBCP-47から`FC_LANG`を立てる実装があり、この挙動はChromiumの経路しだいで変わります。そこで`home/dot_config/fontconfig/fonts.conf`（実配置先`~/.config/fontconfig/fonts.conf`）でgeneric familyの並びそのものに手を入れ、WenQuanYi Zen Heiより前にNoto Sans / Serif / Mono CJK JPを置いています。Latinは従来どおりDejaVuを先に残すため、英字の見た目は変わりません。prefer先の実体は`base_apt_packages`の`fonts-noto-cjk`（約89MiB）で導入します。

`fonts-noto-cjk`を入れるだけでは並びは変わりません（`64-wqy-zenhei.conf`の`prefer`が勝ちます）。実機では導入直後の`fc-match 'sans-serif:charset=76f4'`が`WenQuanYi Zen Hei`のままで、この`fonts.conf`を適用して初めて`Noto Sans CJK JP`になりました。

この設定のトレードオフとして、ChromiumのCJKフォールバックは言語を問わずNoto CJK JPの字形になり、中国語ページもSC字形ではなく日本語字形で描画されます。一方、`lang`を渡すfontconfig利用側（Pango系など）は`lang=zh-cn`でSCを選ぶため影響を受けません。`fonts-wqy-zenhei`は削除すると他の利用側への影響が広く、戻しにくいため残していますが、残してもChromiumの中国語ページの描画はWQYには戻りません。

![設定前: WenQuanYi Zen Hei（中国語字形）](./images/fontconfig-cjk-before.png)

![設定後: Noto Sans CJK JP（日本語字形）](./images/fontconfig-cjk-after.png)

上は設定前（WenQuanYi Zen Hei）、下は設定後（Noto Sans CJK JP）です。`置`の上部、`直`の下端、`令`の最終画、`骨`の内側で字形の差が分かります。どちらも`font-family: system-ui, sans-serif`で描画したChromiumのスクリーンショットです。

このファイルはchezmoiが丸ごと管理するため、手元で追記した`<alias>`は次回の`chezmoi apply`で上書きされます。日本語フォントを変える場合は`home/dot_config/fontconfig/fonts.conf`のfamily名を差し替え、置き換え先も`base_apt_packages`へ追加してください。

導入後は次で確認できます。

```bash
fc-match -s sans-serif | grep -E 'Noto Sans CJK JP|WenQuanYi' | head -2
fc-match 'sans-serif:charset=76f4'   # 直 (U+76F4)。Chromium相当の文字単位解決
./tests/fontconfig-smoke.sh
```

1行目が`Noto Sans CJK JP`ならOKです。`fc-match "sans-serif:lang=ja"`の結果だけでは判断できません。`lang`を条件にしたルールが効かない環境では、これがNotoを返してもCJKの描画は中国語字形のままになる場合があります。最終確認はChromiumで`直`と`令`を含むページを描画して字形を見ることです。

## 開発時の確認

```bash
./tests/static.sh
```

## CI

`.github/workflows/ci.yml`が`gitleaks`、`static`、`lockfile`の3 jobを実行します。

- `gitleaks`: 履歴全体からsecretを検出します。
- `static`: `./tests/static.sh`を実行します。
- `lockfile`: workflowが使うactionの参照と`.github/workflows/actions.lock`が一致することを検証します。

workflowが使う外部actionは`.github/workflows/actions.lock`でcommitに固定します。workflow側は`actions/checkout@v6.1.0`のようにバージョン付きのrefで書き、実行時はlockfileに記録されたcommitが使われます。lockfileは直接の依存だけでなく推移的依存も記録し、参照先リポジトリの`owner_id` / `repo_id`も保持します。

lockfileは手で編集せず、`gh-actions-lock`で再生成します。actionやworkflowを追加・変更したら、同じPRでlockfileを更新してください。

```bash
gh extension install github/gh-actions-lock
gh actions-lock
```

`lockfile` jobは`gh actions-lock --verify`を実行し、lockfileが古い場合は失敗します。Dependabotがactionを更新するPRでは、lockfileも同じPRで更新されます。lockfileの差分は依存更新としてレビューします。`commit`の変更は実行されるコードの変更、`owner_id` / `repo_id`の変更は参照先リポジトリの変更を意味します。

lockfileの対象外は、runner image、container image、`run:`内でのツールinstall、reusable workflowです。reusable workflowを呼び出す場合は、呼び出し元でfull commit SHAに固定してください。

## miseの管理範囲

`base`と`personal`の両プロファイルで、次のランタイムとportable CLIをmise経由で導入します。

- Node.js 26.x（LTS）、Bun 1.x、uv
- ripgrep、fd、tree-sitter CLI、ShellCheck、Neovim 0.12.x、Lazygit、Lazydocker、Yazi、Starship、Herdr、Playwright CLI

`ripgrep`はPi Package専用の一時依存ではなく、`base` / `personal`の両profileでmiseが恒久的に管理する共通CLIです。`pi-session-recall`の`session_search`はglobal sessions root全体を`rg -i -F`で検索するため、global JSONLが増えても高速かつliteralな検索を標準経路として再現できます。`rg`がない場合のgrep / Node scan fallbackはPackage側に残りますが、workstationではrgを優先backendとして利用します。

`shellcheck`は`./tests/static.sh`のlint stageでBashスクリプトを検査します。CIの`ubuntu-slim`はmiseを使わないためAPT版を導入しますが、workstationではmiseのlockfileで版を固定します。

Python本体はmiseで管理しません。プロジェクトの`.python-version`に基づくPythonと`.venv`はuvに委譲し、Ubuntuの`python3`はOS管理のままにします。nvm、APT版Neovim、ツールごとの手動PATH追加は使用しません。

対話シェルでは`mise activate bash --shims`を使い、mise管理ツールのshimをPATHの先頭に置きます。バージョン固有のインストール先を直接PATHへ残さないため、bootstrapやmise更新後も既存のユーザー用バイナリが管理対象CLIを隠しません。

login shellではUbuntu既定の`~/.profile`が`~/.bashrc`の読み込み後に`$HOME/bin`と`$HOME/.local/bin`をPATHの先頭へ置くため、`home/modify_dot_profile`が`~/.profile`の末尾でmise shimsを再前置して順序を戻します（miseが無い環境ではno-op）。shimを隠すので、mise管理ツールと同じ名前のバイナリは`~/.local/bin`などへ置かないでください。`~/.local/bin/gh`のような古い単体インストールはbootstrapの管理外であるため、不要ならユーザーが手動で削除し、mise shimへ解決することを確認します。

```bash
rm ~/.local/bin/gh
bash --login -ic 'command -v gh'
```

削除後は`~/.local/share/mise/shims/gh`が表示されます。

CLIツールの用途と基本的な起動方法は[CLIツールガイド](cli-tools.md)を参照してください。

`provisioning/mise/config.toml`はグローバルmise設定の配布元、`provisioning/mise/mise.lock`はUbuntu 26.04 x86_64で検証する実バージョンとダウンロード情報を保持します。これらはmiseのプロジェクト設定として検出されないパスに置き、bootstrapが`~/.config/mise/`へ配置します。Herdr以外はbootstrapがlocked modeで導入するため、lockfileにない版への暗黙更新は行いません。HerdrはAI CLIとしての更新頻度を優先し、bootstrapごとに`latest`を解決してローカルのlockfileを更新します。

Pi本体はmiseのtool定義および`mise.lock`では管理しません。`personal`の`update-ai`がmise管理のNode.js/npm環境へ入り、Safe-chain経由で`@earendil-works/pi-coding-agent@latest`を`--ignore-scripts`付きで導入・更新します。このinstallは[Safe-chainの節](#safe-chain)の`--safe-chain-skip-minimum-package-age`でageゲートだけを外し、malware検査は有効なまま最新版を入れます。Piを選択したときは続けてPi公式Package managerで`npm:pi-web-access`、`npm:pi-codex-image-gen`、`npm:@howaboua/pi-codex-conversion`、`npm:@ogulcancelik/pi-session-recall`をglobal packageとして導入・更新します。これらのPi Packageはageゲートを維持します。

更新時は、Ubuntu 26.04 x86_64で次を実行し、差分と動作を確認します。

- `MISE_CONFIG_DIR`でリポジトリの`provisioning/mise/`をグローバル設定ディレクトリに切り替え、`~/.config/mise/config.toml`を参照・更新対象から除外します
- `MISE_CONFIG_FILE`（`MISE_GLOBAL_CONFIG_FILE`）は、リポジトリが`$HOME`配下にある場合に`~/.config/mise/config.toml`が祖先ディレクトリのプロジェクト設定として優先されるため、この用途では機能しません

```bash
MISE_CONFIG_DIR="$PWD/provisioning/mise" mise upgrade
MISE_CONFIG_DIR="$PWD/provisioning/mise" mise lock -g --platform linux-x64
MISE_CONFIG_DIR="$PWD/provisioning/mise" MISE_LOCKED=1 mise install
```

Playwright CLIのChromiumは、`base` roleのmise tool導入後にCLIが要求するrevisionを`playwright-cli install-browser chromium`で揃えます。手動で`mise upgrade`を実行した場合は、次回smokeのheadless `about:blank` open→closeでrevisionのずれやブラウザ不足を検知します。

```bash
./tests/playwright-cli-smoke.sh
```

smokeが失敗した場合は、原因別に復旧します。ブラウザのrevisionずれや不足なら Chromium を再同期してからsmokeを再実行します。

```bash
playwright-cli install-browser chromium
./tests/playwright-cli-smoke.sh
```

CLIの既定channelはシステムのGoogle Chromeで、このワークステーションには入れていません。そのため`~/.playwright/cli.config.json`（sourceは`home/dot_playwright/cli.config.json`）で既定browserを`chromium`（channel `chrome-for-testing`）に固定しています。smokeは`--browser=chromium`を明示する経路と、省略する経路の両方をopen→closeします。省略する経路はプロジェクト設定の影響を受けないよう一時ディレクトリで実行し、失敗したときはchezmoiの反映漏れを指摘します。

反映漏れの場合は、`./bootstrap`ではなく対象ファイルだけをchezmoiで配布します（`./bootstrap`は既定で`personal` profile全体を適用するため）。

```bash
mkdir -p ~/.playwright
chezmoi apply --source "$PWD/home" --no-tty --force ~/.playwright/cli.config.json
./tests/playwright-cli-smoke.sh
```

## Neovim

設定はchezmoiが`~/.config/nvim`へ配置し、Neovim本体はmiseだけで管理します。初回起動時にプラグインを取得します。

```bash
./tests/neovim-smoke.sh
type -a nvim
mise which nvim
```

プラグイン更新の担当者は、Neovimで`:Lazy update`を実行し、生成された`lazy-lock.json`の差分と上記smoke testを確認してください。Masonで導入するLSPサーバーとTreesitterパーサーは生成物のためGit管理しません。

### LSPサーバー

Mason経由で次の4つのLSPサーバーを導入・管理します。

| サーバー | Masonパッケージ名 | 用途 |
|---|---|---|
| lua_ls | `lua-language-server` | Lua（Neovim設定） |
| ts_ls | `typescript-language-server` | TypeScript / JavaScript |
| jsonls | `json-lsp` | JSON |
| bashls | `bash-language-server` | Bashスクリプト |

各LSPサーバーは`vim.lsp.config`と`vim.lsp.enable`で有効化します。`automatic_enable = false`はLSPの自動有効化だけを止め、`ensure_installed`に宣言したサーバーはsetup時に未導入であれば自動installされます。そのため初回起動から利用可能です。smoke testはinstall状態を検証し、不足時は明示的にinstallします。

### Treesitterパーサー管理方針

nvim-treesitterは`main`ブランチを使用します（`master`はアーカイブ済み）。Neovim 0.12以降の組み込みTreesitterでハイライト・インデントを有効化し、プラグインはパーサー管理に専念します。パーサーのコンパイルには`tree-sitter` CLI（>= 0.26.1）が必須で、miseで管理します。

管理パーサー（13個）: bash, json, lua, markdown, markdown_inline, query, vim, vimdoc, javascript, typescript, tsx, yaml, toml

パーサーの追加はsmoke testのインストールスクリプトとファイル存在確認の更新をセットで行います。`:TSInstall`は非同期のため、headless smoke testではLuaから`require("nvim-treesitter").install()`を呼び出し`vim.wait`で完了を確認します。

### WSLクリップボード連携

WSL環境では`/proc/version`を確認し、Windows側の`clip.exe`と`powershell.exe`が利用可能であれば`vim.g.clipboard`にWSL専用のcopy/pasteコマンドを設定します。

- **copy**: `clip.exe`（レジスタ`"+"`と`"*"`の両方）
- **paste**: `powershell.exe -NoLogo -NoProfile -Command [Console]::Out.Write((Get-Clipboard -Raw).replace("`r", ""))`（レジスタ`"+"`と`"*"`の両方、CRLF除去済み）
- **cache_enabled = 0**: 更新検出を毎回行う

WSLまたはclipboardコマンドが利用できない環境では、Neovimの自動プロバイダー検出へフォールバックし、起動を妨げません。基本設定として`clipboard=unnamedplus`を維持します。

### 主要UI機能とキーマップ

#### 基本操作

| キー | 機能 |
|---|---|
| `<leader>w` | ファイル保存 |
| `<Esc>` | 検索ハイライト解除 |
| `[d` / `]d` | 前/次のdiagnosticへジャンプ |
| `<leader>q` | diagnostic一覧表示 |

#### ファイルツリー（nvim-tree）

| キー | 機能 |
|---|---|
| `<leader>e` | ツリー表示切替 |
| `<leader>E` | ツリーへフォーカス |
| `<leader>f` | 現在ファイルをツリーで表示 |
| `yp` | 相対パスをコピー |
| `yP` | 絶対パスをコピー |

#### バッファ操作（Bufferline）

| キー | 機能 |
|---|---|
| `<S-h>` | 前のバッファ |
| `<S-l>` | 次のバッファ |
| `<leader>bp` | バッファピッカー |
| `<leader>bc` | 現在のバッファを閉じる |
| `<leader>bo` | 他のバッファを閉じる |
| `<leader>1`〜`<leader>9` | 指定位置のバッファへ移動 |

#### LSP

| キー | 機能 |
|---|---|
| `gd` | 定義へジャンプ |
| `gr` | 参照一覧 |
| `K` | ホバー表示 |
| `<leader>rn` | リネーム |
| `<leader>ca` | コードアクション |
| `<leader>lf` | フォーマット（非同期） |

#### その他

| キー | 機能 |
|---|---|
| `<leader>m` | Masonを開く |
| `<leader>ff` | ファイル検索（Telescope） |
| `<leader>fg` | grep検索（Telescope） |
| `<leader>fb` | バッファ一覧（Telescope） |
| `<leader>fh` | ヘルプ検索（Telescope） |

Catppuccin Mocha colorschemeを使用し、lualine（global statusline）、nvim-scrollbar（cursor/diagnostic/gitsigns/handle表示、searchハイライト連携なし）、Gitsigns（current line blame、1000ms遅延）を統合します。

### 自動テストとWSL手動確認

headlessのsmoke testはプラグイン同期、4つのLSPサーバー、13個のTreesitterパーサー、プラグイン読み込み、オプション値、キーマップ、clipboard設定、`vim.deprecated`を検証します。

```bash
./tests/neovim-smoke.sh
```

WSL環境での手動確認は、Windows側のクリップボード連携を検証します。

1. Neovimでテキストをyank（`y`）します。
2. Windows側のアプリケーションで貼り付け（`Ctrl+V`）できることを確認します。
3. Windows側でテキストをコピー（`Ctrl+C`）します。
4. Neovimで貼り付け（`p`）できることを確認します。

クリップボードが動作しない場合は、WSL側で`clip.exe`と`powershell.exe`が利用可能か確認してください。

```bash
which clip.exe
which powershell.exe
cat /proc/version | grep -i microsoft
```

## Yazi

Yazi本体はmise、`~/.config/yazi/yazi.toml`とpackage宣言はchezmoiで管理します。標準テーマと標準キーマップを使い、plugin本体、flavor本体、cache、履歴、preview生成物、runtime stateはGit管理しません。fresh HOME相当の設定読み込みは次で確認できます。

```bash
./tests/yazi-smoke.sh
```

pluginやflavorを追加・更新する場合は`package.toml`の宣言を更新して`ya pkg install`を実行し、取得物をcommitせず上記smoke testを再実行してください。Yazi本体の更新は「miseの管理範囲」の手順でlockfileも更新します。

## HerdrとAI CLI

### WSL起動時のHerdrサーバー

systemdが有効なWSLでは、`base`と`personal`のどちらのbootstrapでも`herdr.service`を登録します。次回のディストリビューション起動時に、設定を適用したLinuxユーザー権限で`herdr server`が立ち上がります。端末からは`herdr`でそのセッションに接続できます。

既にbootstrap済みの環境では、リポジトリのルートからHerdrのサービス登録だけを実行できます。`-K`でsudoの認証を行います。

```bash
(cd ansible && ansible-playbook playbook.yml -K --extra-vars workstation_profile=base --tags herdr-service)
```

稼働中のペインを閉じずに設定を適用できるよう、サービスの有効化は次回のWSL起動から反映します。起動後に状態と接続先を確認できます。

```bash
systemctl status herdr.service
herdr status server
```

Windowsログオン時にWSL自体を起動する手順は[PC再起動後の自動起動](#pc再起動後の自動起動)を参照してください。

### Herdr本体とAI CLI integration

Herdr本体はmiseで管理します。Herdrはbootstrapごとに`latest`を解決するため、リポジトリのlockfileに記録されたHerdr版は固定値として扱いません。Claude Code、Codex CLI、OpenCode、Pi、Antigravity CLIは`personal`プロファイルだけで導入し、`personal_ai_tools`で選択されたCLIだけにHerdr公式integrationを導入します。integrationはAI CLI本体の導入後に`herdr integration install <agent>`で設定し、`herdr integration status`で選択対象が`current`であることを検証します。選択から外れた既存integrationは自動削除しません。廃止した`cagent`も例外ではなく、bootstrapが削除するのはリポジトリ管理の`~/.config/cagent/config.yaml`だけです。`mise`で導入したcagent CLI本体と`~/.config/cagent`配下の残置物は残るため、不要なら手動で削除します（具体的なコマンドは後述）。`base`プロファイルではAI CLI本体・integrationとも導入しません。

各AI CLIの導入・更新方式は次のとおりです。PiとCodex CLIはnpmをSafe-chain経由で`--ignore-scripts`付きで導入します。Claude CodeとOpenCodeは各公式installerで最新版を導入します。Antigravity CLI（`agy`）は公式installerで導入し、2回目以降は`agy update`で更新します（installerは`~/.local/bin/agy`が既にあると何もせず終了するため、再実行では更新されません）。Antigravity CLI内蔵のbackground updaterは`init.bash`の`AGY_CLI_DISABLE_AUTO_UPDATE`で停止し、更新主体を`update-ai`へ一本化します。Herdr integration名は`antigravity-cli`でtool名と一致しないため、`personal_herdr_integration_names`で対応づけます。

OpenCodeはv2系（`https://opencode.ai/v2/install`、パッケージは`@opencode/cli`）を使い、v1系のinstallerは使いません。v1へ戻す場合はバイナリと設定をv1形式へ揃えます（手順は後述）。なお、各AI CLIの認証は手動で行います。

Herdr integrationが生成するhook/pluginはHerdrが所有し、chezmoi sourceには含めません。AI CLIの既存設定本体は、現在の所有関係を維持します。

Herdr TUIのワークツリー作成のキー割当は`~/.config/herdr/config.toml`で`new_worktree`（既定`prefix+shift+g`）を`prefix+p`へ変更し、重複する`previous_tab`は未割当にします。repo rootのスペースを選択して`prefix+p`を押すと、右クリックメニューの`New worktree`と同じフォームが開きます。Herdrの仕様上、worktree作成はrepo parent workspaceから開始する必要があり（APIは子ワークツリーの指定を`linked_worktree_source`で拒否するため）、子ワークツリーを選択した状態では作成できません。

`u7chan.worktree-pi`（`worktree.created`イベントで新しいroot paneにpiを起動する自作プラグイン）は廃止しました。ワークツリーの作成から最初のペインでのエージェント起動までをWebコンソール（hwc）の「新しいワークツリー」で行うため、TUIの`prefix+p`／`New worktree`で作ったワークツリーにはshellが残ります。既にlink済みの環境のlinkと`~/.config/herdr/local-plugins/worktree-pi/`はbootstrapの管理対象外であり、不要ならユーザーが手動で削除します（`herdr plugin unlink u7chan.worktree-pi`、必要なら`rm -rf ~/.config/herdr/local-plugins/worktree-pi`）。

`personal` roleは、ビルド済みの自作プラグイン`u7chan.file-viewer`（`~/workspace/herdr-file-viewer/`）を`personal_herdr_local_plugins`の宣言に従って`herdr plugin link --enabled`でリンクします。プラグイン本体のcloneとbuildは各プラグインのリポジトリが所有し、workstation-configはプラグインのファイルもバイナリも管理しません。宣言したルートにビルド済みバイナリが無い場合はリンクせず、clone先とbuildコマンドを表示してbootstrapを続行します（ビルド手順の正本は各プラグインのREADME）。宣言から外したプラグインのunlinkは自動では行わないため、不要になったら`herdr plugin unlink u7chan.status-board`のように手動で外します。

常看板（`u7chan.status-board`）は廃止しました（確認待ち・受付・使用量の表示はWebコンソールへ一本化）。そのため、fresh環境でclone・buildが必要な自作プラグインはファイルビューアだけです。既にlink済みの環境のlinkと`~/.config/herdr/local-plugins/herdr-status-board/`はbootstrapの管理対象外であり、不要ならユーザーが手動で削除します（`herdr plugin unlink u7chan.status-board`、必要なら`rm -rf ~/.config/herdr/local-plugins/herdr-status-board`）。

新しいPC（fresh workstation）では、`mise`と`make`を導入する**最初の`./bootstrap`を先に実行**し、プラグインをclone・buildしてから`./bootstrap`をもう一度実行します（`mise`が見つからない場合は新しいシェルを開いてから実行します。2回目の`personal` roleがリンクと有効化を行います）。`herdr plugin link`はビルドを実行しないため、リンクはビルド後に行う必要があります。初回はプラグインが未ビルドのため、リンクせずに下記の復元手順が警告として表示されます。

```bash
# 1. 最初のbootstrap（mise・make・Herdr本体・AI CLI・Herdr integrationを導入）
./bootstrap

# 2. ファイルビューア
git clone https://github.com/u7chan/herdr-file-viewer ~/workspace/herdr-file-viewer
(cd ~/workspace/herdr-file-viewer && CGO_ENABLED=0 mise exec go@1.27.0 -- go build -trimpath -o bin/herdr-file-viewer ./cmd/herdr-file-viewer)

# 3. もう一度bootstrap（ビルド済みのプラグインをリンクして有効化する）
./bootstrap
```

このリポジトリのmise設定はGoをpinしていないため、freshな環境では`go build`がそのままでは通りません（`go`が未導入なら`go: command not found`、miseにGoがあってもpinが無ければ`No version is set for shim: go`で失敗します）。Goが未導入/未pinの場合は、上記のように`mise exec go@1.27.0 -- ...`でtoolchainを一時導入してからビルドします（バージョンはプラグインの`go.mod`の`toolchain`に合わせます）。Goをpin済みの環境では`CGO_ENABLED=0 go build -trimpath -o bin/herdr-file-viewer ./cmd/herdr-file-viewer`のままで構いません。

キーバインドは`home/dot_config/herdr/config.toml`（chezmoi管理）で、`prefix+f`をファイルビューアに割り当てます。プラグインが未リンクの環境ではこのキーは動作しないため、先にリンクを復元してください。`~/.config/herdr/.secrets`などのトークン・webhookはユーザーruntimeとして扱い、リポジトリにも配布物にも含めません（Herdr所有の`~/.config/herdr/plugins/config/`も同様に管理しません）。

| Agent | Herdrが生成・更新するruntime artifact | chezmoiの管理範囲 |
|---|---|---|
| Claude Code | `~/.claude/settings.json`のHerdr hook entries、`~/.claude/hooks/herdr-agent-state.sh` | `~/.claude/statusline/`（`statusline.sh`・`statusline.jq`、chezmoi）、および`claude/settings.json`の`theme`・`statusLine`・`permissions.defaultMode`・`syncClaudeAiSkills`・`syncClaudeAiPlugins`（bootstrap merge）。それ以外の個人設定はユーザー管理 |
| Codex CLI | `~/.codex/hooks.json`、`~/.codex/herdr-agent-state.sh` | 管理しない。設定・model catalog・auth・session・履歴はユーザーruntime |
| Antigravity CLI | `~/.gemini/config/hooks/herdr-agent-state.sh`、`~/.gemini/config/hooks.json` | `antigravity/settings.json`の`permissions.allow`だけ（bootstrap merge）。それ以外は管理しない。`~/.gemini/antigravity-cli/`（`antigravity-oauth-token`・会話DB・履歴・ログ・updater）と`~/.gemini/config/`（`config.json`・`mcp_config.json`・`projects/`）はagyのruntimeとして扱う。Herdrが書く`hooks.json`と`hooks/`だけはHerdr所有 |
| OpenCode | `~/.config/opencode/plugins/herdr-agent-state.js`、`~/.config/opencode/cli.json`、`~/.config/opencode/tui.jsonc`、`~/.config/opencode/herdr-tui-session.js`、`~/.config/opencode/herdr-opencode/`、`~/.config/opencode/package.json` / `package-lock.json` / `node_modules` / `.gitignore`（OpenCode 2のTUIプラグイン登録は`cli.json`が正本で、`tui.jsonc`はv1の残置物） | `~/.config/opencode/opencode.json` |
| Pi | `~/.pi/agent/extensions/herdr-agent-state.ts` | ユーザー設定・`~/.pi/agent/sessions/**`・履歴は管理しない。ただしPi選択時のみchezmoiが管理するのは4ファイルのみ: WSL2/Windows Terminal向けキーバインド（画像貼り付け`Alt+V`、メッセージキュー復元`Alt+Up`）の`~/.pi/agent/keybindings.json`、openai-codexのモデル別context budget（`modelOverrides`、コンパクション費用対策）の`~/.pi/agent/models.json`、pi-web-accessのcuratorを開かない`workflow: "auto-summary"`デフォルトを`create`属性で配布する`~/.pi/agent/web-search.json`（既存ファイルは上書きしないため、API keyなどの手動追加はユーザーruntime）、チャット出力のIssue / PR番号・コミットSHAをマークダウンリンクにするユーザー全体の指示を配布する`~/.pi/agent/AGENTS.md`。Pi Packageのsession recallもglobal user runtimeとして扱う |

auth、履歴、DB、session、cache、ログ、Herdr生成stateはGit管理しません。Claude Codeのstatus lineは`~/.claude/statusline/statusline.sh`がstatusLine JSONにgitのブランチ名を添えて`statusline.jq`へ渡し、Issue・PR・model・ctx・prompt cache・rate limitを1行に組み立てます。表示には`jq`とNerd Fontのアイコンが必要です（フォントは[Windows Terminalの設定](windows-terminal.md)を参照）。OpenCode 2ではTUIプラグインの登録先が`~/.config/opencode/cli.json`へ変わり、このファイルはHerdrが更新するruntimeとしてリポジトリの管理対象に含めません。Herdr公式integrationの詳細な対象パスとnative session restoreの条件は[公式integrationドキュメント](https://herdr.dev/docs/integrations/)を参照してください。

PiのHerdr extensionとPi Packagesは別の管理境界にあり、前者はHerdr、後者はPi Package managerが所有します。Package導入時も`~/.pi/agent/extensions/herdr-agent-state.ts`を上書きせず、Piの組み込みツール登録を変更しません。

Pi本体と4つのPi Packageの更新入口は`update-ai --pi`です。`personal_ai_tools`に`pi`が含まれるbootstrapでは同じ処理が走り、`myupdate`も設定された選択対象を`update-ai`へ渡します。Piはv0.84.2以上、Node.jsはv22.19以上を前提とし、各Packageが未導入なら`pi install <source>`、導入済みなら`pi update <source>`を実行します。Pi本体のinstallだけがageゲートを外し、malware検査は本体とPackageの両方で有効なままです。適用範囲の詳細は[Safe-chainの節](#safe-chain)を参照してください。Packageの詳細な用途、要件、設定所有権、責務境界は[Pi Packages一覧](pi-packages.md)を正本とします。

`update-ai`はPi公式の`npmCommand`を`["mise", "exec", "node", "--", "safe-chain", "npm"]`へ設定し、既存の`settings.json`をJSONとして読み戻してこのキーだけをatomicにmergeします。Packageの登録、`~/.pi/agent/npm/`、`~/.pi/agent/sessions/**`、`~/.pi/agent/session-recall.json`、その他のユーザー設定はPiまたはユーザーが所有し、chezmoiは管理しません。

chezmoiがPiユーザー設定として管理する例外は次の4ファイルです。

- `home/dot_pi/agent/keybindings.json`: WSL2/Windows Terminal向けのPiキーバインドです。Windows Terminalは`Ctrl+V`を自身で処理するため、Piの`app.clipboard.pasteImage`を`Alt+V`へ、`app.message.dequeue`を`Alt+Up`へ割り当てています。
- `home/dot_pi/agent/models.json`: `modelOverrides`を定義します。他の設定ファイルには依存せず、Piは`~/.pi/agent/models.json`だけを読み込み元にします（`~/.pi/config.json`はPiの設定ファイルとして存在しません）。モデルの役割と利用コストに応じたcontext budgetをcontext windowへ反映しており、GPT-6 Astra / GPT-6.1 Sol / GPT-5.6 Sol / Terraは`contextWindow`を256384へ上書きして自動コンパクションを240,000（`contextWindow - reserveTokens`、既定reserve 16K）で発火させ、GPT-5.6 Luna / GPT-6 Lunaは`contextWindow: 1050000`で最大context window付近まで使えるようにします。budgetの判断理由は[AIモデルのcontext budgetポリシー](ai-model-context-budget.md)を正本とします。
- `home/dot_pi/agent/create_web-search.json`: pi-web-access v0.10.4以降の`web_search`ではcuratorブラウザが自動で開いてサマリーのApprove待ちになるため、`create`属性で`workflow: "auto-summary"`だけを配布し、ブラウザを開かずモデル生成サマリーを返します。pi-web-access 0.29.0で設定パスが`~/.pi/web-search.json`からPiのagent dir（`~/.pi/agent/web-search.json`）へ変更されたため、配布先もagent dirとしています。旧ファイルが残っていて新パスにファイルが無い場合だけ、bootstrapが`chezmoi apply`前に新パスへ移動してから配置します（新旧両方がある場合は移行せず、旧ファイルは残りますが0.29.0以降は読まれません）。`create`属性のため既存ファイルを上書きせず、API keyなどの手動追加は次回bootstrapでも維持されます。
- `home/dot_pi/agent/AGENTS.md`: チャット出力でIssue / PR番号やコミットSHAに触れるときにマークダウンリンクとして示し、リンクのowner / repoはカレントディレクトリのoriginから取る規約を、ユーザー全体の指示ファイルとして`~/.pi/agent/AGENTS.md`へ配布します。

bootstrapは`personal_ai_tools`に`pi`が含まれる場合だけ`WORKSTATION_PI_SELECTED=true`をchezmoiへ渡してこれらを配置し、未選択・`base`プロファイルでは`~/.pi/agent/keybindings.json`と`~/.pi/agent/models.json`を削除します（`~/.pi/agent/web-search.json`・`~/.pi/agent/AGENTS.md`・旧`~/.pi/web-search.json`も同様に削除します）。完全管理の3ファイル（`keybindings.json`・`models.json`・`AGENTS.md`）はローカルで直接編集した内容が次回bootstrap時にリポジトリの宣言状態へ戻りますが、`~/.pi/agent/web-search.json`は`create`属性のため編集内容が維持されます。

```bash
update-ai
./tests/ai-clis-smoke.sh
./tests/pi-packages-smoke.sh
```

chezmoiが管理するのは`~/.config/opencode/opencode.json`などのallowlist化した非機密設定だけです。`~/.config/opencode/opencode.json`はOpenCode 2の形式で配布し、更新確認の停止は`update`、プロジェクト外アクセスは`permissions`の順序ルール（`*`の`ask`の後に`/tmp/*`の`allow`）で表現します。auth、履歴、DB、session、cache、ログ、Herdr生成stateはGit管理しません。

Codex CLIは`personal_ai_tools`の既定対象に含まれ、`update-ai --codex`で個別に導入・更新できます。[公式npm package](https://github.com/openai/codex#installing-and-running-codex-cli)の`@openai/codex`を、mise管理のNode.js/npmとSafe-chain経由で`--ignore-scripts`付きで導入します。ageゲートは維持し、`npm_config_before`で「現在時刻 - minimum package age（既定48時間）- 1時間」までに公開されたバージョンを解決します。`home/dot_codex/`の設定管理は復活させず、`~/.codex/config.toml`とmodel catalog、auth・session・履歴はユーザー管理のまま保持します。bootstrapによる旧Codex設定の削除も行いません。

Antigravity CLI（`agy`）も`personal_ai_tools`の既定対象で、`WORKSTATION_PERSONAL_AI_TOOLS=antigravity ./bootstrap personal`のようにsubsetでも選べます。導入は[公式installer](https://antigravity.google/docs/getting-started/)（`curl -fsSL https://antigravity.google/cli/install.sh | bash`）で行いますが、installerは`~/.local/bin/agy`が既にあると`already installed`で終了するため更新には使えません。そのため`update-ai --antigravity`は、未導入ならinstaller、導入済みなら`agy update`を実行します。CLIは既定で15分間隔のbackground self-updaterを持ちますが、`init.bash`の`AGY_CLI_DISABLE_AUTO_UPDATE=true`で停止し、更新主体を`update-ai`（`myupdate`）へ一本化します（Claude Codeの`DISABLE_AUTOUPDATER`と同じ方針）。`agy update`はこの変数の影響を受けず、明示実行では常に最新版を確認します。

`~/.gemini/antigravity-cli/antigravity-oauth-token`（mode 600）はOAuthトークンの保存先で、WSL2ではkeyringではなくこのファイルが使われます。そのため`gnome-keyring`などのsecret-service daemonは不要です。このファイルと会話DB・履歴・ログ・`~/.gemini/config/`配下のagy設定はユーザーruntimeとしてGit管理しません（Herdr所有の`~/.gemini/config/hooks.json`と`hooks/`を除く）。installerは`~/.bashrc`と`~/.profile`へ`# Added by Antigravity CLI installer`付きのPATH追記を行うため、`personal` roleがその行を削除してchezmoi管理の`init.bash`へ一本化します。

`~/.gemini/antigravity-cli/settings.json`は、`permissions.allow`だけをリポジトリが持ちます。Antigravity CLIが選択されている場合、bootstrapが`scripts/merge-antigravity-settings`で`antigravity/settings.json`の`permissions.allow`をこのファイルへpath単位でmergeします。配列は足し合わせず丸ごと置き換えるので、リポジトリの定義が正本です。承認ダイアログの「always allow」でagyが保存したルールや手で書き足したルールは、次のbootstrapで消えます。残すものは`antigravity/settings.json`へPRで足してください。`model`・`trustedWorkspaces`・`permissions.deny`などほかのキーは保持します。

許可するのは、agent-harnessのスキル配布先（`~/.agents/skills`と、そのsymlinkの`~/.claude/skills`）にある`gh`・`playwright`・`herdr`・`review`の`scripts/*.sh`だけです。直接の呼び出しと`bash <パス>`の2形を通し、パスはregexでユーザー名を含めません。`bash`などの広い接頭辞は許可しません。`pw.sh`のブラウザ操作（`run-code`を含む）と、`herdr/scripts/`直下のすべてのスクリプトも、承認なしで通る範囲に含みます。これには別エージェントの起動スクリプトのほか、herdrスキルが「人間が実行する」と定める`claude-trust.sh`（Claudeの信頼設定の書き込み）と`scope-grant.sh`（委譲の越境の認可）も含まれます。agent-harnessの`_docs/skill-distribution.md`はPlaywrightとHerdrの承認を残す方針ですが、この環境では作業が止まらないことを優先しています。コマンド名の位置でパスを引用符で囲んだ呼び出し（`"<パス>" 引数`）は、agyがどのルールにも当てず承認が出るため、引用符なしで呼びます。

ワークスペース外のスキルファイルの読み取り（`read_file`）は、agyの実行モードがauto（既定）なら承認が出ないため、ルールを持ちません。`accept-edits`などauto以外のモードで使うと、スキルの`SKILL.md`を読むたびに承認が出ます。その場合は`read_file(<releasesの絶対パス>)`が必要です。ユーザー固有のパスになるので、fragmentには入れていません。

cagentはOpenCode Goのランチャーとして導入していましたが、使用しておらず、OpenCode 2ではトップレベルの`opencode --model`が使えないため撤去しました。`home/dot_config/cagent/`は削除済みです。chezmoiはsourceから消えたファイルの配置先を削除しないため、bootstrapが旧`~/.config/cagent/config.yaml`を削除します。`mise`で導入したcagent CLI本体と`~/.config/cagent`配下の残置物はbootstrapの管理対象外であり、不要ならユーザーが手動で削除します（`mise uninstall --all cagent`、必要なら`rm -rf ~/.config/cagent`）。

### OpenCode v2 から v1 へ戻す

v1 installerは`opencode`バイナリをv1系へ戻しますが、設定はv1形式である必要があります。v2形式の`permissions`をv1が読むと`V2 permissions are not supported by OpenCode V1`で設定の読み込みに失敗します（`--version`と`--help`は設定を読まないため成功します）。

1. `home/dot_config/opencode/opencode.json`をv1形式（`autoupdate`と`permission.external_directory`）へ戻し、`./bootstrap personal`で配置し直します。v2移行前のcommitから同ファイルを復元するのが確実です。
2. バイナリをv1系へ戻します。

```bash
curl -fsSL https://opencode.ai/install | bash -s -- --no-modify-path
```

v1 installerは1.xに固定する実装のため、v1 installerの再実行でv2へ戻ることはありません。v2 installerが作る`~/.opencode/bin/opencode2` shimは残りますが、`~/.opencode/bin/opencode`を呼ぶだけなので、v1バイナリを入れればv1として起動します。v1を継続利用する場合は1の変更をリポジトリへコミットして、`update-ai`を再びv2 installerのまま実行しないようにします。

WSL再起動後は次を実行し、Herdr、および選択済みAI CLIがmise配下または所定のLinux binaryへ解決され、Windows側のshimへフォールバックせず、選択済みHerdr integrationが`current`であることを確認します。引数なしの場合は既定の5種類（Antigravity CLI / Claude Code / Codex CLI / OpenCode / Pi）を確認します。subsetを適用した場合は、選択したCLIを引数に渡します。

```bash
./tests/wsl-restart-smoke.sh
WORKSTATION_PERSONAL_AI_TOOLS=opencode,pi ./bootstrap personal
./tests/wsl-restart-smoke.sh opencode pi
```

native session restoreの実機確認では、選択済みCLIをHerdrのpane内で起動してsessionを作成した後、WSLを再起動し、Herdrへ再接続します。各paneが通常のshellではなく、対応するCLIのnative sessionとして復元されることを確認してください。認証や実モデルへのリクエストは自動テストの対象にしません。

シェル初期化が反映されない場合は、一時的にmiseのshimを有効化してcommand hashを破棄してから再確認します。

```bash
eval "$(~/.local/bin/mise activate bash --shims)"
hash -r
type -a gh herdr agy claude codex opencode pi
```

### 開発ツールの手動更新

`personal`プロファイルは、開発ツールをまとめて同期更新する`myupdate`を配置します。必要なときに手動で実行し、次の順序で処理します。

1. `personal_ai_tools`で選択したAI CLIを`update-ai`で更新（空ならスキップ）
2. agent-harnessのスキル配布を`dist.sh update`で更新（Piの選択とは独立）
3. `mise upgrade herdr`
4. `mise audit`で既知の脆弱性を表示（3まで成功したときだけ）

agent-harnessは既定で`~/.local/share/agent-harness`にpinned releaseを置き、`~/.agents/skills`へper-skill linkを張ります。初回だけAnsibleがpinned SHAを配り、以後は`myupdate`が`origin/main`を追います。

`~/.claude/skills`は`~/.agents/skills`へのsymlinkとしてbootstrapが用意します。実ディレクトリや別のsymlinkが既にある場合は置き換えず、自動でもlinkしません。ただし、既存の`link-dirs`に`~/.claude/skills`が記録されている場合はbootstrapもその記録を使うため、実ディレクトリにもlinkし、同名の実パスがあれば停止します。その場合は`dist.sh update --link-dir ~/.agents/skills`で記録を`.agents`だけに戻してから再実行してください。実ディレクトリへlinkしたい場合は、同名の実パスを解消したうえで`dist.sh update --link-dir ~/.agents/skills --link-dir ~/.claude/skills`のように必要なdirを明示してください。bootstrapのupdateは`link-dirs`の記録（初回は`~/.agents/skills`）を使います。`--link-dir`は追加ではなく置換なので、増やすときは全dirを渡してください。

Codexの探索パスは未測定のため、`~/.codex/skills`へのlinkはまだ追加していません。`dist.sh status`でserving revisionと記録・linkの一致を確認できます。非既定のrootやrepoを使う場合は`AGENT_HARNESS_HOME`と`AGENT_HARNESS_REPO_URL`をユーザー環境にも設定してください（bootstrapはrole変数、myupdateは環境変数を使うため）。

Pi packageから移行する既存機では、`personal_agent_harness_migrate_pi=true`を一度だけ指定してbootstrapします。初回updateが`--replace-links`で旧linkを置き換え、旧`agent-harness` leaf linkを削除し、`pi list`に登録があれば`pi remove git:github.com/u7chan/agent-harness --no-approve`で解除します。移行中は新しいセッションを起動せず、完了後に各セッションを`/reload`してください。参照機は移行済みのため指定しません。

各処理は失敗時に5秒待ってその処理だけを1回再試行し、失敗しても後続処理を続けます。標準出力・標準エラーへ結果を直接表示し、いずれかの処理が2回とも失敗した場合は終了コード1を返します。多重起動はロックで抑止し、競合時は終了コード3で終了します。再provisioningのmise、AI CLI更新も同じロックへ参加します。Herdrの更新主体はmiseであり、`herdr update`は使用しません。

開始時に`==> Safe-chain coverage`の表を出力し、更新経路ごとのSafe-chain適用範囲を可視化します。列は`target`、`npm path`（npm経由か）、`age gate`です。`pi core`は`age gate`が`skipped`（`update-ai`のinstallが`--safe-chain-skip-minimum-package-age`を使う）、`pi packages`と`codex`は`SAFE_CHAIN_MINIMUM_PACKAGE_AGE_HOURS`（既定48h）、`claude`・`opencode`・`antigravity`・`herdr`はnpmを経由しないため`-`です。agent-harnessはgit配布でnpmを経由しないため、この表の対象外です。選択されていないAI CLIは表示せず、`WORKSTATION_UPDATE_AI_TOOLS`と`SAFE_CHAIN_MINIMUM_PACKAGE_AGE_HOURS`へ追従します。`SAFE_CHAIN_MINIMUM_PACKAGE_AGE_HOURS`が整数でない場合は開始前に終了コード2で失敗します。

SafeChainのブロック（minimum package age / malware検知）は同じ入力で必ず再発するため、再試行せずに理由を表示して後続処理へ進みます。ageの場合はブロックされたパッケージ名と、時間を置くか`update-ai`と同じ`npm_config_before`で解決する旨を表示します。SafeChain以外の失敗は従来どおり5秒待って1回だけ再試行します。なお`pi update --extensions`を直接実行した場合は`myupdate`の外なので、この分類は働きません。

各ステップの出力は`tee`でコンソールへ流しつつ`~/.local/state/workstation-update/step-<label>.log`（labelの空白は`-`へ置換。例: `step-mise-upgrade-herdr.log`、`step-agent-harness.log`）へ複製し、失敗時はそのパスを案内します。この複製によりinstallerのstdoutがパイプになるため、TTY検出に依存するツールは表示が簡素になる場合があります。

```bash
myupdate
```

更新対象は`~/.config/workstation/myupdate.conf`へ展開されます。手動テストなどで一時的に変更する場合は、`WORKSTATION_UPDATE_AI_TOOLS=opencode,pi myupdate`のように環境変数で上書きできます。空文字を指定するとAI CLI更新をスキップしますが、agent-harnessのスキル更新は実行されます。

Codex CLIを含む既定対象への更新は`./bootstrap personal`でスクリプトと設定を再配置してから`myupdate`を実行します。subsetを指定している場合は`personal_ai_tools`（または`WORKSTATION_PERSONAL_AI_TOOLS`）へ`codex`を追加してください。Codexだけを一時的に更新する場合は`WORKSTATION_UPDATE_AI_TOOLS=codex myupdate`を使います。

3つの更新がすべて成功した後の最後に`mise audit --json`を実行し、mise管理ツールの解決済みバージョンに既知の脆弱性がないかをOSV.devで照合します。出力は`mise audit: <n> known vulnerabilities in <n> tool versions (<n> with a fix, <n> high or critical); not checked: <n>`で、`not checked`はmiseが照合対象を持たないツール数（例: neovim）です。レポートは`~/.local/state/workstation-update/mise-audit.json`へ残し、前回と同じadvisoryは再表示せず、新しいものだけを`mise audit: <n> new since the last run`に続けて`no fix`または`fix <version>`付きで表示します。毎回の実行がそのまま定期監視になり、同じ指摘の読み飛ばしを避けられます。

この照合は助言であり、`myupdate`の成否には影響しません。検知があっても終了コードは0のままで、miseが古くて`audit`を持たない場合、`jq`が無い場合、OSV.devへ到達できない場合も`mise audit skipped:`を1行出して更新結果は変えずに終わります。解決に失敗した場合（configとlockfileの不一致など）は`mise audit skipped: mise could not check every tool version (exit 1): <未解決のバージョン>`を出し、空のレポートを「脆弱性なし」として扱わず、前回のレポートも上書きしません。一部だけ未解決のまま検知がある場合は`mise audit: incomplete; not resolved: <未解決のバージョン>`を追加し、その回を次回の差分基準にしません。

照合対象はmise管理ツールだけで、APT、AI CLIのinstaller、Dockerイメージは含みません。検知を理由に`mise upgrade --vulnerable`を実行しないでください。lockfileとPRレビューを通す方針と衝突します。`audit`はmise 2026.11.12以降が必要で、Ansibleが入れるpinは`ansible/vars/main.yml`が所有します。

Piを選択した更新では、Pi本体の更新後に`pi-web-access`、`pi-codex-image-gen`、`@howaboua/pi-codex-conversion`、`@ogulcancelik/pi-session-recall`の導入・更新と登録確認まで行います。最後に`==> Pi versions`ブロックが出るため、ageゲートで見送った版と実際に入った版を更新ログだけで判別できます。bootstrapと`myupdate`を複数回実行しても、Pi Package managerが同じglobal sourceを重複登録しないようにします。conversionのmanaged configも同じ処理で冪等に更新します。

## Bashのローカル設定

共通のBash初期化はchezmoi管理の`~/.config/workstation/shell/init.bash`から読み込みます。Ubuntu標準の`~/.bashrc`はそのまま残し、管理済み初期化ファイルを読み込むブロックだけを追加します。

共通aliasとして`g=git`、`h=herdr`、`open <path>`を管理します。`open`はWSL標準の`explorer.exe`と`wslpath`を使い、Windows側のエクスプローラーでLinuxのファイルまたはディレクトリを開きます。

マシン固有のworkspace aliasなどは、`~/.config/workstation/shell/local.bash`へ記述してください。このファイルはGitおよびchezmoiの管理対象外で、bootstrapは既存内容を変更せずmode 600を維持します。

```bash
# ~/.config/workstation/shell/local.bash
alias work='cd "$HOME/src/example"'
```

secret、認証情報、履歴、session stateは`local.bash`にも保存しないでください。

## 個人CLI

`personal`プロファイルは、リポジトリの`scripts/personal-bin/`から次のCLIを`~/.local/bin`へ配置します。`base`プロファイルには配置しません。

日常的な使い方と短縮コマンドは[個人CLIコマンドガイド](personal-cli.md)を参照してください。

### Git cleanup

マージ済みPRのローカル作業ブランチを片付ける場合は、そのブランチをcheckoutしたprimary worktreeで実行します。ベースブランチ（`main`、`master`、`develop`）では`gh`を呼ばず、`origin`からのfast-forwardだけを行います。

```bash
gpc
```

未追跡ファイルを含むdirty tree、linked worktree、detached HEAD、未マージPR、PRのhead不一致、`main`・`master`・`develop`以外のPR baseでは停止します。ベースブランチでは`origin`からfast-forwardするだけで、成功時に更新後の短縮SHAを表示します。作業ブランチでは成功時だけbaseへ切り替え、`origin`からfast-forwardして、対象PRのローカルhead branchだけを削除します。remote branch、他のローカルブランチ、worktree、stashは変更しません。

Agent worktreeの一括整理は、primary worktreeから実行します。既定はdry-runです。

```bash
gac
gac --apply
gac --apply --force
```

対象はGitに登録されている`../<repo-name>-worktrees/`配下のworktreeと、それぞれに紐づくローカルブランチだけです。名前だけで推定したブランチ、別パスのworktree、remote branchは対象にしません。`--apply`は削除前に全対象を検査し、dirty worktreeまたは既定remote branchへ未マージのブランチが1つでもあれば、何も削除せず停止します。`--force`はこの検査を上書きしますが、検出範囲は広げません。

### HTTP server

カレントディレクトリをlocalhostだけへ公開する場合は`http`、LANへ公開する場合は`http-lan`を使います。引数はPython標準の`http.server`へ渡します。

```bash
http 8000
http-lan 8000
```

`http-lan`は確認なしで`0.0.0.0`へbindし、起動時に警告とLAN用URLを表示します。Windows Firewallなどホスト側の設定は変更しません。

### Claude provider launcher

`myclaude`はprovider別設定を読み、同じmodelをClaude Codeの各model tierへ割り当てて起動します。

```bash
myclaude --list
myclaude zai
myclaude deepseek --version
```

設定はGit管理外の`~/.config/envs/<provider>/.env`へ置きます。ファイルは現在ユーザー所有の通常ファイルかつmode 600でなければ実行を拒否します。

```dotenv
BASE_URL="https://provider.example"
API_KEY="replace-with-secret"
MODEL="provider/model-name"
```

```bash
chmod 600 ~/.config/envs/<provider>/.env
```

`.env`はshellとしてsourceせず、`BASE_URL`、`API_KEY`、`MODEL`の3キーだけを解析します。値やAPI keyは表示せず、secretファイル自体もリポジトリやchezmoiでは管理しません。

開発時のfixture testは次で実行します。破壊操作は一時Gitリポジトリ内だけで行います。

```bash
./tests/personal-cli-smoke.sh
```

## Safe-chain

[Aikido Safe-chain](https://github.com/AikidoSec/safe-chain)は、npm/yarn/pnpm/npx/pnpx、Bun、およびpip/uv/poetry経由でインストールされる悪意あるパッケージをブロックします。本体は[AikidoSec/safe-chain](https://github.com/AikidoSec/safe-chain)の公式GitHub Releaseから導入し、バージョンは`ansible/vars/main.yml`の`safe_chain_version`で固定します。現在のpin対象は**1.5.12**です。

bootstrapは公式のバージョン付きインストールスクリプトをダウンロードし、チェックサムを検証してから実行します。再実行時は、既存のSafe-chainバージョンを確認し、pinと一致する場合はスキップします。旧Bun globalインストール（`~/.bun/bin/safe-chain`）からの移行は全環境で完了済みのため、bootstrapによる削除タスクは撤去しています。残骸が見つかった場合は手動で削除してください。

shell integration（`~/.safe-chain/scripts/init-posix.sh`）は、chezmoi管理の`init.bash`から読み込みます。Safe-chainのインストーラーが`~/.bashrc`へ直接追加するsource行はbootstrapが削除するため、unmanagedな`~/.bashrc`への依存を残しません。

`~/.safe-chain/`以下のバイナリ、生成されたCA証明書、malware list、取得データはすべて機器固有の生成物です。リポジトリおよびchezmoiの管理対象外とし、手動でコピーしません。

更新時は、新しいリリースのバージョンとチェックサムを`ansible/vars/main.yml`へ記入し、Ubuntu 26.04 x86_64で次を実行して動作を確認してください。

```bash
./bootstrap base
./tests/safe-chain-smoke.sh
```

Pi本体のinstallは`--safe-chain-skip-minimum-package-age`でageゲートだけを外します。本体の依存には`@types/node`（`protobufjs`経由）や`@aws-sdk/*`・`@smithy/*`（Bedrock経由）のような公開頻度の高い推移的依存があり、`@earendil-works/*`の除外方式ではこれらのscopeを実行コードごと除外する必要が生じるためです。ゲートが無効になるのはこのinstallコマンドの解決全体で、malware検査は変わらず全パッケージへ適用され、`SAFE_CHAIN_MINIMUM_PACKAGE_AGE_HOURS`はこのinstallに影響しません。Pi本体のnpm更新には`--ignore-scripts`を付けます。

Pi PackageはPi本体とは別の第三者提供packageであり、`pi`の`npmCommand`（miseとSafe-chainを通る）と`npm_config_before`によるageゲートを維持します。`update-ai`は`pi install` / `pi update`の直前に`npm_config_before`へ「現在時刻 - minimum package age - 1時間」を設定し、解決対象をageゲートを通過済みのバージョンだけに限定します。`SAFE_CHAIN_MINIMUM_PACKAGE_AGE_HOURS`を設定している環境ではその値を基準にし、動的値は`pi`経由のPackage manager内部npmにも伝播します。トレードオフとして、Pi Packageは公開からage（既定48時間）経過後の最新版が入るため、更新反映が最大age分遅れます。

`update-ai --pi`はインストール後に`==> Pi versions`ブロックを出力し、Pi本体と4つのPi Packageについて、実際に入った版とageゲートが見送った版を区別します。Pi本体はageゲートを外しているため、最新版が入っていれば`(age gate skipped)`、registry照会に失敗した場合は`(registry lookup failed; update status unknown)`と表示します。

Pi Packageの見送りは`<installed> -> <latest> deferred until <時刻> (published <時刻>)`（UTC。`deferred until`はageと1時間のマージンを通過する時刻）、ゲート通過済みの最新版が入っていれば`(newest allowed version)`と表示します。見送りかどうかは、その実行でinstallに使ったcutoff（`npm_config_before`の値）に対して判定するため、更新中にゲート期限を跨いでも正常な据え置きを未適用と誤判定しません。`published`はregistryの値をそのまま表示し、`deferred until`は秒未満を切り上げた「実際に入る秒」を示します。ゲート通過済みなのに古い版が入っている場合は更新が効いていないため、`update-ai:`警告をstderrへ出します。

registry照会は`--safe-chain-skip-minimum-package-age`付きの読み取り専用metadata queryです。ageゲートはmetadataから若い版を抑制し、その通知をstdoutへ追記してJSON parseを壊すため、ゲートを外して真の最新版を読みます（downloadがないためmalware検査の対象は変わりません）。照会に失敗しても更新自体は成功として扱い、`(registry lookup failed; age gate status unknown)`と表示します。

Pi Packagesの導入、重複登録防止、未管理設定の保持は外部モデルを使わずに確認できます。

```bash
pi --version
pi list
./tests/pi-packages-smoke.sh
```

Piのキーバインド・models.json・web-search.json・AGENTS.mdの配置は`jq`とchezmoiを使って確認できます。`WORKSTATION_PI_SELECTED`の有無による`.chezmoiignore`の切替と、選択時の配置内容、非選択時に既存ファイルを触らないことを検証します。

```bash
./tests/pi-keybindings-smoke.sh
```

pi-web-access 0.29.0以降が読む`~/.pi/agent/web-search.json`は`home/dot_pi/agent/create_web-search.json`の`create`属性で配布します。選択時にファイルが無ければ非機密デフォルト（`workflow: "auto-summary"`）だけが展開されること、既存ファイル（API keyなどを手動追加済み）が上書きされないこと、未選択時に`.chezmoiignore`が対象外にして既存ファイルを触らないことを検証します。bootstrapは旧`~/.pi/web-search.json`が残っていて`~/.pi/agent/web-search.json`が無い場合だけ、`create`属性がデフォルトだけの新ファイルを作る前に新パスへ移動します（新旧両方がある場合は移行されないため、旧ファイルにだけ追加したAPI keyなどは0.29.0以降は読まれません）。

```bash
./tests/pi-web-search-smoke.sh
```

実際に`Alt+V`で画像を貼り付け、`Alt+Up`でメッセージキューを復元できるかはWindows Terminal上のPi入力欄での人力確認が必要です。

手動のWeb access smokeでは、Piを起動して`web_search`、`fetch_content`、`get_search_content`、`source_check`が表示されることを確認します。API keyなしのzero-config search、Codex subscription login済み環境でのOpenAI search認証再利用は外部ネットワーク状態に依存するため、CIの必須条件にはしません。

画像生成の手動smokeは`openai-codex`へ`/login`した新しいPi sessionで行います。`OPENAI_API_KEY`を設定せずに画像生成を依頼し、`codex_generate_image`の呼び出し、結果の表示、追跡可能な保存path、有効かつ0 byteでないPNG/JPEG/WebP、tracked filesに差分がないことを確認します。続けて生成画像の背景変更などを依頼し、元画像を残したまま編集結果が別画像として得られることを確認します。実モデルと外部backendを使うためCIの必須条件にはしません。

Codex conversionの手動smokeは`node --version`がv22.19以上、`pi --version`がv0.84.2以上のUbuntu 26.04 WSL2で行います。新しいPi sessionでCodex modelを選択し、`exec_command`による`pwd` / `git status --short`、`apply_patch`によるfixture編集、長時間コマンドの`write_stdin`継続、画像fixtureへの`view_image`を確認します。`/codex`のstatusにWeb/image toolが表示されず、`pi-web-access`の4つのWeb toolと`codex_generate_image`は同時に表示されることを確認します。`file` / `ldd`と実行smokeで`exec_bridge`、`apply_patch`、`view_image`のbundled helperを確認し、`GLIBC_* not found`、loader error、`exec_bridge` startup failureがないことを確認します。非Codex/GPT modelへ切り替えた後は通常のPi tool surfaceへ戻り、adapter toolが残留しないことも確認します。認証・外部backend・native helperを使うためCIの必須条件にはしません。

Pi session recallの手動smokeは、同一・別project directoryのglobal session scopeとprivacy boundaryを確認します。`/tmp/pi-recall-project-a`で`RECALL_SMOKE_7F31A`のような一意なmarkerを含むsession A1を作成して終了し、`/tmp/pi-recall-project-b`の新規session B1からmarkerを自然言語で質問してください。`session_search`がcurrent cwdに限定されずA1の`~/.pi/agent/sessions/**`を発見し、`session_query`がA1の判断を回答することを確認します。query modelを`openai-codex`（または`/session-recall`で選択したmodel）にして実際の回答まで確認します。sessionには機微情報が含まれる可能性があり、`session_query`は選択した会話をquery modelへ送るため、送信先と認証状態を確認してください。認証・外部LLMが必要なためCIの必須条件にはしません。

CIのstatic jobは`ubuntu-slim`上でbootstrapやmise installを行わず、`tests/static.sh`がmanaged tool設定と実環境の`command -v rg` / `rg --version`を検証します。そのためCIだけはAPTで`ripgrep`を導入します。これはworkstationの導入経路をAPTへ変更するものではなく、mise管理の恒久的なrg優先backendをCIで再現するための依存関係です。

## プロンプト

シェルプロンプトはStarshipで一元管理します。本体はmise、設定はchezmoi管理の`~/.config/starship.toml`で行います。Bashは`init.bash`でStarshipを一度だけ初期化し、独自のPS1や`git_branch`関数は使用しません。

presetはStarship公式の[no-nerd-font](https://starship.rs/presets/no-nerd-font)をそのまま使い、記号を絵文字とpowerline記号に限定しているためNerd Fontは不要です。ただしPowerline記号（U+E0A0など）の字形は端末のフォントとフォールバックに依存します。presetは`format`を指定しないためデフォルトの2行表示になります。

デフォルトの`format`は`$all`で、対応するクラウド設定があると`$gcloud`・`$aws`・`$openstack`がアカウント名・プロファイル名・プロジェクト名を表示し得ます。`$pulumi`はPulumiアカウント名やownerを含むスタック名を、`$docker_context`は`DOCKER_HOST`の接続URI（ユーザー名を含み得る）を表示します。エージェントがTTYを読む経路で個人情報が渡らないよう、`gcloud`・`aws`・`openstack`・`docker_context`・`pulumi`は`disabled = true`にしています。`azure`・`kubernetes`・`localip`・`mise`・`nats`は既定で無効です。`username`はroot・`LOGNAME`が実ユーザー名と異なる場合・SSH接続時のいずれか、`hostname`はSSH接続時にのみ表示されます。設定を反映する場合は次を実行してください。

```bash
chezmoi apply ~/.config/starship.toml
```

## Git・GitHub設定

GitHubへの接続はHTTPSへ統一します。初回clone前の`git`と`gh`は[初期セットアップ手順](bootstrap-prerequisites.md)に従いAPTで手動準備します。bootstrap後はmiseが管理する`gh`がlockfileでバージョン固定され、`PATH`上でAPT版より優先されるため、再セットアップ時の再現性はmiseが保証します。APT版`gh`は認証専用で残るため、不要になったら手動で削除します。chezmoiは次の非機密設定だけを管理します。

- `user.name`: `u7chan`
- `user.email`: `34462401+u7chan@users.noreply.github.com`
- default branch: `main`
- global ignore: `~/.config/git/ignore`
- GitHubのSSH形式URLからHTTPSへの書き換え
- 以下のGit alias

```gitconfig
[alias]
  s = status
  ss = status -s
  b = branch
  sw = switch
  swc = switch -c
  swm = switch main
  f = fetch --verbose
  fa = fetch --all --verbose
  fp = fetch --prune --verbose
  fap = fetch --all --prune --verbose
  pl = pull --verbose
  plr = pull --rebase --verbose
  plm = !git fetch origin main --verbose
  p = push --verbose
  puo = push -u origin HEAD
  cm = commit
  cma = commit --amend --no-edit
  lg = log --oneline --graph --decorate
  last = log -1 HEAD
  unstage = restore --staged .
  discard = restore .
```

上記に含まれないaliasや、`safe.directory=*`、token、credential、SSH鍵、ssh-agent、keychain、署名鍵はこのリポジトリへ保存しません。

認証とcredential helperは構成管理しません。初回clone前に次を手動で実行してください。

```bash
gh auth login --hostname github.com --git-protocol https --web
gh auth setup-git
gh auth status
```

chezmoiのGit設定は、`gh auth setup-git`が`~/.gitconfig`へ追加したcredential helperを保持します。
