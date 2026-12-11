# Pod-Text-Fancy 設計メモ

日付: 2026-12-01（2026-12-02 改訂）

## 今の設計（2026-12-02）

0.01 の実装に合わせた要約。細かい指定は Pod::Text::Fancy の POD にある。
「目的と背景」から後は 2026-12-01 に書いた当初の設計の記録で、この節と違うところは
この節が正しい。

### 折り返し

- すべて Text::ANSI::Fold で行う。Pod::Text の折り位置をまねる仕組みは取り除いた。
  簡単な仕組みで日本語の POD を読めるようにすることを優先する。
- ぶら下げで、指定した幅を 4 桁まで超えてよい。`MANWIDTH` や `-w width` は希望の長さで、
  物理的な上限ではない。
- ワイド文字の間と、全角の句読点や括弧の後にあるソースの改行を取り除く（ansifold の
  `--refill` と同じ）。韓国語は空白で語を区切るので、ハングルの隣の
  改行は空白にする。ただし全角の句読点や括弧の後は、日本語が自然に出ることを優先して、次が
  ハングルでも取り除く。`=item` のタグは表示幅で数える。
- 語の区切りは Text::ANSI::Fold 2.42 の `boundary => 'space'` に任せる。キリル文字などの語と、
  `S<>` の改行しない空白では切れない。2.41 までは内部変数を上書きしていた。
- 既知の問題: 禁則が ASCII の記号にも効き、`%hash` や `:name` が分かれることや、ASCII だけの
  行が幅を超えることがある。直すなら Text::ANSI::Fold 側で行う。

### 装飾

- テーマは `quiet`（既定）、`light`、`dark`、`none`。途中で作った `bold`（Termcap 風）と
  `pandoc` は、`quiet` にまとめた。
- 方針は落ち着いた見た目。色相は基調色の一つだけにして、濃淡と太字、斜体で区別する。
- `quiet` は色を使わず、`base` を指定したときだけ基調色を使う。端末の明暗を決めないので、
  見出しは白と黒のどちらの背景でも読める明るさ（`=y50`）にする。
- 見出しは前景色で表す。背景を塗ると、perldoc では文字の前に余白がなく窮屈に見える
  （Markdown は先頭に `#` があるので気にならない）。
- `C<>` と整形済み段落の背景は同じ色（`${tint}`）で、基調色から作る。24bit が使えない端末では、
  6x6x6 のうち 4 と 5 だけでできた色（白と灰色を除く）になるようにする。`dark` では暗い灰色。
- `dark` の `${tint}` は `${base}*s25=l19`、24bit が使えない端末では `L04`（235）。当初の
  `l16` と `L03`（234）は、暗い端末の背景とほとんど区別できなかったので、明るくした。
  RebeccaPurple の base で `l25`、`l22`、`l19` を見比べて、`l19` に決めた（2026-12-11）。
- 整形済み段落の背景は、段落の中で最も浅い字下げの 1 桁手前から塗る（字下げの位置から塗ると
  窮屈に見える）。文字の位置は動かさない。整形済み段落には必ず 1 桁以上の字下げがあるので、
  1 桁の余白はいつも取れる（perlintro のように 1 桁で書く文書もある）。2 桁では取れないことがある。
  字下げの深さを意図して変えている場合があるので、固定の字下げにはそろえない。
- リンクは下線だけで、基調色があればその色の下線にする
  （Term::ANSIColor::Concise 3.07 で加えた `_` を使う）。
- `wall` を指定すると、ページ全体に背景を敷く。既定では敷かない。
- `colormap` で要素ごとに変えられる。

### perldoc（Pod::Perldoc::ToFancy）

- `-w theme:名前` を指定したら、端末でなくても必ず使う。指定がなければ、STDOUT が端末で、
  `TERM` が設定されていて `dumb` でないときだけ `quiet` を使う。
- `NO_COLOR` が空でない値なら、どちらの場合も装飾しない。
- 幅は `-w width`、`MANWIDTH`、端末の桁数からぶら下げの 4 桁を引いた値、76 の順で決める。

## 目的と背景

素の `perldoc` は、日本語などのワイド文字を含む POD をきれいに表示できない。
Pod::Text は幅を文字数で数え、ASCII 空白でしか折り返さない。
`=encoding utf8` の日本語 POD は 1 段落がそのまま 1 行になり、端末の幅からはみ出す
（`COLUMNS=60` で 148 桁になったのを確認済み）。
Pod::Text::Termcap と Pod::Text::Color は独自の `wrap` を持つので、問題は同じ。

pod-perldocjp-plus のコミット 784fd1e は、`Pod::Text::wrap` を Text::ANSI::Fold で
上書きしてこれを直した。ただ、Pod-PerldocJp の中に入れたままでは配布できない
（PAUSE の権限は ISHIGAKI だけが持ち、co-maint はない。upstream は 2019 年から動いていない。
本体がサポートする Perl のバージョンを変えたくもない）。

そこで、**perldoc だけで使える新しい別ディストリビューション**として出す。
表示幅での折り返しに加えて、mdee のような装飾も持たせる。

## ゴール

- `perldoc -o fancy Foo`（または `PERLDOC="-o fancy"`）で、ワイド文字を含む POD を
  端末の幅に正しく収め、装飾して表示する。
- 一つのクラスに、表示幅での折り返しと装飾（Termcap と Color の役割）の両方を持たせる。
- 要素ごとの色を Term::ANSIColor::Concise の記法で変えられるようにする。

## ゴールにしないこと

- perldocjp への対応（使えるかもしれないが、ゴールにもテストの対象にもしない）。
- Pod-PerldocJp や perldoc 本体を変えること。
- 0.01 では次の機能を入れない（次の版以降の候補）。ベース色からテーマを作る、
  背景色の自動判定（Getopt::EX::termcolor）、コードのシンタックスハイライト
  （Text::ANSI::Highlight）、OSC 8 のリンク、段組み・ページ分け（nup の役割）。

## 失敗とみなすこと（動いても駄目なもの）

- （改訂で削除）ASCII の POD が Pod::Text と完全に一致することは求めない。「今の設計」を参照。
- 色の付いた行を折り返したときに、色が次の行やページャの外にはみ出す。
- 出力をパイプやファイルに流したとき、エスケープシーケンスが混ざる。

## 制約

- Perl 5.14 以上（Text::ANSI::Fold と Term::ANSIColor::Concise が 5.14 を要求する）。
- Minilla（minil.toml + ModuleBuildTiny）。`authority = "cpan:UTASHIRO"`、
  `[release] branch = "main"`（最近の自作ディストリビューションは main。git の既定のブランチも main）。badges は他の自作ディストリビューションに合わせる。
  `minil.toml` の `[FileGatherer] exclude_match` に `'^\.superpowers/'` を入れる。
- push、GitHub でのリポジトリ作成、CPAN へのアップロード、`minil release` は、
  ユーザが指示するまでしない。コミットはローカルのみ。
- `~/perl5` 以下は変えない。

## 検討した案（配布形態）

| 案 | 判断 |
|---|---|
| (A) 新しい別ディストリビューション | **採用**。本体の Perl サポートを変えず、Termcap 問題も素の perldoc も直せる |
| (B) upstream の Pod-PerldocJp に PR | 不採用。perldocjp の既定の経路しか直せず、upstream が反応するか分からない |
| (C) co-maint をもらって本体を出す | 不採用。権限をもらえるか分からず、Perl サポートの問題も残る |

(A) の中では、Termcap と Color のサブクラスを別々に作る案もあったが、
ユーザの判断で「装飾も含めた全部入りの一クラス」にした。名前の候補は Smart、Rich、Plus、
Irodori などで、ユーザの判断で Fancy にした（`Pod::Text::Ansi` は HINRIK が持っていて、
core にも `Pod::Perldoc::ToANSI` があるため、ANSI は不可）。

## 決まっている構成

ディストリビューション `Pod-Text-Fancy`。置き場所は `~/Git/tecolicom/Pod-Text-Fancy`。

### Pod::Text::Fancy

- `Pod::Text` を継承する。Termcap と Color は継承しない。
- **`wrap`**: Text::ANSI::Fold で折り返す（`boundary => 'space'`、`linebreak => LINEBREAK_ALL`、
  `runin`/`runout` = 4）。本文の幅は Pod::Text と同じく `opt_width - MARGIN`。
  ANSI シーケンスは幅 0 として数え、行末で属性を閉じて次の行の頭で開き直す
  （Text::ANSI::Fold がこれを行う。Termcap 独自の後処理は不要）。
- **装飾**: 要素ごとの色ラベルを、Term::ANSIColor::Concise の `ansi_color` で当てる。
  変更するメソッドは見出し（`cmd_head1`〜`cmd_head4`）、`cmd_b`、`cmd_i`、`cmd_c`、
  `cmd_f`、`cmd_verbatim`、必要なら `item` のタグ。
- **幅の計算**: Pod::Text が `length` で幅を数えている箇所（たとえば `item` のタグの長さ）は、
  表示幅（Text::VisualWidth::PP、ANSI を除く）で数え直す。
- **`strip_format`**: 装飾のシーケンスを取り除けるようにする（Pod::Text は、タグの長さなどを
  計算する前にこれを呼ぶ）。
- **テーマ**: `light`（既定）と `dark`。mdee の配色を元に、ベース色 `<RoyalBlue>` を
  light では `=y25`、dark では `=y80` に調整して使う。

  | ラベル | light | dark |
  |---|---|---|
  | head1 | `L25D/${base};E` | `L00D/${base};E` |
  | head2 | `L25D/${base}+y20;E` | `L00D/${base}-y15;E` |
  | head3 | `L25DN/${base}+y20` | `L00DN/${base}-y15` |
  | head4 | `${base}UD` | `${base}UD` |
  | bold (B<>) | `D` | `D` |
  | italic (I<>) | `I` | `I` |
  | code (C<>) | `L00/L23` | `L25/L05` |
  | file (F<>) | `I` | `I` |
  | verbatim | `/L24;E` | `/L03;E` |

- **コンストラクタのオプション**（Pod::Text のものに加える）:
  - `mode => 'light' | 'dark'`
  - `colormap => { head1 => 'RD', ... }`: ラベルごとに色を上書きする
  - `color => 0 | 1`: 0 なら装飾しない（折り返しだけ Pod::Text と違う、plain 相当）
  - `quotes` の既定は `'none'`（`C<>` を囲む引用符を消す。色で区別できるため）。
    `color => 0` のときは Pod::Text の既定（`"`）に戻す。

### Pod::Perldoc::ToFancy

- `Pod::Perldoc::ToTerm` を手本にした薄い層（`Pod::Perldoc::BaseTo` を継承）。
- 幅は ToTerm と同じ順で決める: `-w width:N`、`MANWIDTH`、`stty` の桁数、既定値。
  `stty` から決めた場合だけ、runin の分を引く（「設計者の判断で決めたこと」を参照）。
- ページャが `less` なら `-R` を付ける（ToTerm と同じ）。
- `-w` で受けるオプション: Pod::Text と同じもの（`alt`、`indent`、`loose`、`quotes`、
  `sentence`、`width`）に加えて、`mode`、`color`、`colormap`。`colormap` は
  `-w colormap:head1=RD` のように一つずつ渡し、何度でも指定できる。
- 装飾するかどうか: `NO_COLOR` が設定されているとき、`TERM` が未設定か `dumb` のとき、
  STDOUT が端末でないときは `color => 0` にする。

## 設計者の判断で決めたこと（レビュー役の指摘を受けて）

- **ワイド文字どうしの間の空白を消す**: Pod::Text の `reformat` は、ソースの改行を空白に置き換える。そのため、途中で改行した日本語の段落では、ワイド文字の間に余分な空白が入り、そこが折り返しの位置にもなる。`reformat` を上書きし、**両側がワイド文字である空白（ソースの改行に由来するもの）だけ**を消す。ASCII の出力は変わらない。0.01 に入れる。
- **ぶら下げ（run-in）による幅の超過を許す**（ユーザの判断）: `MANWIDTH` や `-w width` は「1 行をこれくらいの長さにしてほしい」という希望の長さで、物理的な上限ではない。行頭禁則の文字（「。」「」」など）は、原稿用紙の欄外に書く「。」と同じく、はみ出してよい文字である。そのため、指定した幅から runin の分（最大 4 桁）まではみ出すのを仕様とする。`margin` は使わない。
  - 例外（設計者の提案）: 幅を `stty` の端末の桁数から決めたときは、それが物理的な上限なので、端末の桁数から runin を引いた値を幅にする。こうすれば、ぶら下げても端末の端で崩れない。
  - 検討して外した案: `margin => runin`（指定した幅を必ず守るが、ふつうの行が 4 桁狭くなる）、`runin => 0`（試したところ、行頭禁則が効かず「。」」が行頭に来たので不可）。
- **装飾するかどうかの判定**:
  - Pod::Text::Fancy を直接使うときの `color` の既定は 1（Pod::Text::Color と同じく、クラス自身は端末かどうかを調べない）。
  - ToFancy では、`-w color:N` を明示すればそれが最優先（`perldoc -o fancy -w color:1 Foo | less -R` で色が出る）。明示がなければ、`NO_COLOR` が設定されている、`TERM` が未設定か `dumb`、STDOUT が端末でない、のどれかで `color => 0` にする。
  - `perldoc -o fancy -d out.txt` は STDOUT が端末のままなので、装飾がファイルに入る。ToTerm も同じ動作なので、0.01 ではこれを許し、POD の BUGS に書く。

## 実装中に決めたこと（最終レビューを受けて）

- **ワイド文字を含まない段落は Pod::Text と同じ位置で折る**: 折り位置は Pod::Text::wrap で計算し、装飾つきの文字列をその位置で Text::ANSI::Fold の `chops(width => [...])` を使って切る（幅は表示幅で渡し、切った結果を検証して、合わなければ Fold での折り返しに戻す）。日本語の禁則処理は、ワイド文字を含む段落にだけ適用する。理由: Fold で一律に折ると、`S<>` や `C<>` の NBSP で折れる、`%hash` や `:formatname` が分かれる、キリル文字の語が途中で切れる、などで、ASCII の POD が Pod::Text より悪くなった（「失敗とみなすこと」に当たる）。コア POD（perlpod、perlop、perldiag、perlfunc、perlunicode、perlsyn、perlre）で、Pod::Text と出力が一致することを確認した。
- **残っている問題**: 日本語と ASCII が混ざった段落は Fold で折るので、NBSP の後や `%`、`:` の後で折れることがある。Text::ANSI::Fold 側で直すか、こちらで回避するかは未決。
- podlators の最低バージョンは 4.14（4.14、5.01、6.1.1 でテストが通ることを確認）。

## 試作で確かめたこと

使い捨ての試作（Pod::Text::Termcap を継承し、`wrap` だけを Text::ANSI::Fold に差し替えたもの）を
`PERLDOC=-MPod::Text::Spike` で動かし、perldoc でも日本語 POD が端末の幅に収まること、
太字と下線が行末で閉じられて次の行で開き直されることを確認した。

## 実装する人に任せること

- 依存する podlators の最低バージョン。`wrap`、`strip_format`、`item`、`MARGIN`、
  `opt_width` の仕様が変わっていない範囲で決め、手元の 6.1.1（`~/perl5`）以外でも動くかを確かめる。
- `colormap` の値の解析（`label=spec` の形）。
- 見出しに背景色を行末まで敷く `;E` が、Text::ANSI::Fold で折り返しても崩れないかの確認と、
  崩れる場合の対処。
- テストの組み立て。最低限次のことを確かめる:
  - 日本語の段落の全行が、表示幅で「指定の幅 + runin」以内に収まる。ぶら下げのない行は指定の幅以内に収まる
  - 行頭禁則の文字が行頭に来ない
  - ASCII だけの POD を `color => 0` で整形した結果が、Pod::Text の出力と同じか、
    違う場合はどこが違うのか
  - 装飾した行を折り返したとき、各行で属性が閉じている
  - `colormap` と `mode` が効く
  - ToFancy の幅の決め方と、`color` を切るときの条件
