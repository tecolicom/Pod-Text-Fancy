# mode（light / dark）設計メモ

日付: 2026-12-17

## 目的

`perldoc -o fancy` は、`-w theme:dark` を付けないと暗い端末向けの表示にならない。nup
（Text::ANSI::Highlight）と mdee は端末の背景から自動で明暗を選ぶので、perldoc だけ
挙動がそろわない。暗い端末で `-w base:RebeccaPurple` だけを指定すると、`quiet` の
`with_base` の `wall`（`*s50=l97`）や `tint`（`*s50=l93`）のように明るい背景向けの色が出る。

## 方針

「何を飾るか」（theme）と「背景が明るいか暗いか」（mode）を分ける。互換性は考えない
（ユーザーの判断、2026-12-17）。

### 検討した形

1. テーマ `light` / `dark` を別名として残す。→ 互換性が要らないので不要。
2. テーマ名 `light` / `dark` を mode の指定として扱う。→ 構造がわかりにくい。
3. テーマは `quiet` と `none` だけにし、mode を加える。→ 採用。

`quiet` に `base` を付けたものと `light` テーマの違いは、`quiet` が明暗どちらでも読める
ように工夫した部分（`=y50`、文字色 `K`、head3 の斜体）だけだった。mode があれば
その工夫は要らないので、色を付けたときは今の `light` / `dark` テーマの見た目にそろえる。

## 仕様

- `theme`: `quiet`（デフォルト）と `none`。`light` と `dark` は削除し、指定するとエラー。
- `mode`: `light` か `dark`。ほかの値はエラー。
  - 指定がなければ `TERM_BGCOLOR` から決める。判定は Text::ANSI::Highlight の
    `background_mode` と同じ（`#RRGGBB`、`#RGB`、`RGB`（0-5）、`R,G,B` を受け付け、
    輝度 `(30R + 59G + 11B) / 255` が 50 未満なら dark）。それ以外は light。
    依存を増やさないため、関数は Pod::Text::Fancy に書く。
  - perldoc では `-w mode:dark`。
- `base`: 指定すると色が付く。名前だけなら mode に合わせて light は `=y45`、dark は
  `=y65` を付ける。

### 色

| | base なし | base あり |
|---|---|---|
| light | 今の `quiet`（`K` も含めてそのまま） | 今の `light` テーマ |
| dark | 新規（下） | 今の `dark` テーマ |

dark で base なし（仮の値。画面で見て決める）:

    head1 D  head2 D  head3 I  head4 I  bold D  italic I
    tint L04  code L25/${tint}  verbatim /${tint};E  link U  wall /L00

256 色の指定（`color256`、`tint_gray`）は、それぞれ元の表のものを引き継ぐ。

### 削除するもの

- テーマ `light`、`dark`
- `quiet` の `with_base` と `=y50`

## 変更するファイル

- `lib/Pod/Text/Fancy.pm`: `%THEME` の構造、`new`、`background_mode`、POD
- `lib/Pod/Perldoc/ToFancy.pm`: `-w mode`、POD
- `t/02_color.t`、`t/03_tofancy.t`
- README.md（`minil build`）
