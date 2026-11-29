# AIモデルのcontext budgetポリシー

このドキュメントは、AIモデルごとのcontext windowとauto-compaction閾値（context budget）を決めるときの設計原則と、現在の運用値の正本（canonical source）です。価格表やprovider固有仕様をここに固定せず、現在のモデルポリシーと判断理由だけを管理します。

## 設計原則

- モデルが提供する最大context windowを、そのまま常用上限にはしません。最大context windowは「モデル性能」であり、運用で使う「context budget（予算）」とは別物です。
- budgetは **役割 × usage cost × context benefit** で決めます。価格そのものではなく、次の材料から判断します。
  1. モデルの役割（reasoning / reviewer / orchestrator か、worker / sub-agent か）
  2. subscription / provider の利用枠（ChatGPT PlusのWork / Codex利用枠の保護など）
  3. context長による段階課金・usage multiplier の有無
  4. cached input を含む実運用上の消費特性
  5. compact後に必要な出力・作業余白
  6. 長大contextを使うことで得られる作業上の利益
- reasoning / 高コスト側のモデルは小さめのbudgetでauto-compactさせ、利用枠を保護して構いません。
- 低コストなworker / sub-agent向けモデルは、長大contextを許可して作業スループットを優先して構いません。
- provider / modelの料金体系・利用枠が変わったらbudgetを再評価します。
- 新しいモデルを追加するときは「最大contextをそのまま使う」のではなく、この原則でbudgetを判断します。

## 現在のモデルポリシー

| Model | Role | Context budget |
|---|---|---|
| GPT-6 Astra | reasoning / high-cost | 約240Kでcompact |
| GPT-6.1 Sol | reasoning / reviewer | 約240Kでcompact |
| GPT-5.6 Sol | reasoning / reviewer | 約240Kでcompact |
| GPT-5.6 Terra | reasoning / mid-cost | 約240Kでcompact |
| GPT-5.6 Luna | worker / sub-agent | 最大context windowを許可 |
| GPT-6 Luna | worker / sub-agent | 最大context windowを許可 |

判断理由（現在時点の概要。価格表は持ちません）:

- Astra / GPT-6.1 Sol / GPT-5.6 Sol / Terraは高コスト側のため、ChatGPT PlusのWork / Codex利用枠の保護を優先し、約240Kでauto-compactさせます。
- GPT-5.6 Luna / GPT-6 Lunaは低コスト・高スループットのworker向けモデルのため、最大context windowを使えるようにし、長い作業をコンパクションなしで進められるようにします。

## 実装マッピング

### Pi（`home/dot_pi/agent/models.json`）

- `modelOverrides`の`contextWindow`でcontext windowを上書きします。Piの自動コンパクションは`contextWindow - reserveTokens`（既定reserve 16,384）で発火します。
- GPT-6 Astra / GPT-6.1 Sol / GPT-5.6 Sol / Terra: `contextWindow: 256384` → 240,000でcompact。
- GPT-5.6 Luna / GPT-6 Luna: `contextWindow: 1050000` → 約1,033,616でcompact。

### 適用範囲

- 対象はPiの`openai-codex` providerです。Codex CLIの旧設定`home/dot_codex/`と`model-catalogs/workstation.json`は管理対象から外し、budgetはPiの`modelOverrides`だけで表現します。Codex CLI本体を導入しても、CLI側のbudgetや設定は管理しません。
- Codex CLIのmodel catalogはプロンプト本文を各モデルへ埋め込む全置換カタログで、per-model budgetのためだけに数百KiBの生成物を持ち続ける必要がありました。この管理コストも削除の理由です。

## 再評価のトリガー

- 新しいモデルを利用し始めたとき。`modelOverrides`の対象外モデルはprovider既定のcontext windowで動作するため、利用を始める場合はこの原則でbudgetを判断してください。
- providerの料金・利用枠・usage multiplierが変わったとき
- Piのコンパクション仕様（reserve、クランプ率）が変わったとき

## 関連

- 使用量（quota）の取得元と確認手順は[AI CLIの使用量（quota）取得](ai-usage-quota.md)を参照してください。
