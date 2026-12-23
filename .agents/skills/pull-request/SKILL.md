---
name: pull-request
description: このリポジトリで PR のタイトルを作成・変更するときに使う。
---

- PR タイトルは Conventional Commits に従い、`type(scope): summary` の形式で変更の概要を短く書く
  - 変更対象が複数あり、共通の `scope` がなければ `type: summary` にする
- 差分や依頼内容から主な変更を一つ選び、何が変わるかを `summary` に書く
  - 実装の詳細は省く
  - 依存関係の更新なら、更新対象の名前までで止める
- タイトルだけを求められたら、説明を添えずにタイトルだけを返す

## 例

- `feat(darwin): add loop`
- `refactor(pi): remove pi-subagents`
- `fix(ci): すべてのPRでLintを実行する`
