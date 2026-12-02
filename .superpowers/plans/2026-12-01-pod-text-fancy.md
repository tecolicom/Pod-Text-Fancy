# Pod-Text-Fancy 実装計画

> 2026-12-01 に書いた計画の記録。実装は済んでいて、その後に設計を変えたところがある。今の設計は設計メモの「今の設計」を見ること。

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `perldoc -o fancy` で、ワイド文字を含む POD を表示幅で折り返し、mdee 風に装飾して表示する CPAN ディストリビューション Pod-Text-Fancy を、手元で（リリースせずに）作る。

**Architecture:** `Pod::Text::Fancy` は Pod::Text を継承し、`wrap` を Text::ANSI::Fold に、要素ごとの装飾を Term::ANSIColor::Concise に任せる。`Pod::Perldoc::ToFancy` は Pod::Perldoc::ToTerm を手本にした薄い層で、幅を決め、`less -R` を付け、装飾するかどうかを判定してから Pod::Text::Fancy を呼ぶ。

**Tech Stack:** Perl 5.14+、Pod::Text（podlators）、Text::ANSI::Fold、Term::ANSIColor::Concise、Text::VisualWidth::PP、Minilla（ModuleBuildTiny）、Test::More。

**Spec:** `.superpowers/specs/2026-12-01-pod-text-fancy-design.md`（同じリポジトリの中。実装する人は必ず両方を読む）

## Global Constraints

- 置き場所: `~/Git/tecolicom/Pod-Text-Fancy`（git のブランチは `main`）
- `requires 'perl', '5.014';`
- Minilla: `module_maker = "ModuleBuildTiny"`、`authority = "cpan:UTASHIRO"`、`badges = [ 'github-actions/test', 'metacpan' ]`、`[release] branch = "main"`、`[FileGatherer] exclude_match = ['^\.superpowers/']`
- runin = 4、runout = 4、`boundary => 'space'`、`linebreak => LINEBREAK_ALL`、`margin` は使わない
- 本文の折り返し幅は `opt_width - MARGIN`。ぶら下げで runin の分（4 桁）まで超えてよい
- 既定のモードは `light`。ベース色は light が `<RoyalBlue>=y25`、dark が `<RoyalBlue>=y80`
- 色ラベルと既定値は spec の表のとおり（head1〜head4、bold、italic、code、file、verbatim）
- push、GitHub でのリポジトリ作成、CPAN へのアップロード、`minil release` はしない。コミットはローカルのみ。`~/perl5` 以下は変えない
- コミットメッセージに `Claude-Session:` 行を入れない。`Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` を付ける

## Review Focus

1. **URL のような、幅より長い ASCII の語**: Pod::Text と同じく、語の途中で切ってでも幅に収める（無限ループや空行を出さない）。→ Task 2 の `long word` テスト。
2. **ワイド文字を含む `=item` のタグ**（`=item 名前` や `=item B<foo>`）: タグの後ろに本文を続ける場合、表示幅で桁がそろう。"Bizarre space in item" の警告を出さない。→ Task 2 と Task 3 の `item` テスト。
3. **入れ子の装飾が折り返しをまたぐ場合**（`B<太字の中に C<code> がある長い文>`）: 各行で属性が閉じ、次の行で開き直される。→ Task 3 の `nested across wrap` テスト。
4. **verbatim の段落にタブや、幅を超える日本語がある場合**: Pod::Text と同じく折り返さず（コードを壊さない）、背景色が行ごとに閉じる。→ Task 3 の `verbatim` テスト。
5. **`NO_COLOR` が空文字列の場合**: no-color.org の規約どおり、空なら無視して装飾する。→ Task 4 の `color decision` テスト。

---

### Task 1: ディストリビューションの骨組み

**Files:**
- Create: `minil.toml`、`cpanfile`、`Build.PL`（Minilla が生成）、`Changes`、`LICENSE`、`.gitignore`、`.github/workflows/test.yml`
- Create: `lib/Pod/Text/Fancy.pm`（package、`$VERSION = "0.01"`、`use parent 'Pod::Text'`、POD の NAME だけ）
- Create: `lib/Pod/Perldoc/ToFancy.pm`（package と `$VERSION` だけ）
- Create: `t/00_compile.t`、`t/data/ja.pod`、`t/data/en.pod`

**Interfaces:**
- Produces: 上の二つのパッケージがロードできること。テスト用の POD ファイル。

- [ ] **Step 1:** scratchpad で `minil new Pod::Text::Fancy` を実行し、生成されたファイルを `~/Git/tecolicom/Pod-Text-Fancy` へコピーする（既存の `.superpowers/` は残す）。`git init -b main`。
- [ ] **Step 2:** `minil.toml` を Global Constraints の値にする。`.gitignore` は Text-ANSI-Fold のものを元にし、`/Pod-Text-Fancy-*` を足す。`.github/workflows/test.yml` は Text-ANSI-Fold のものを写し、matrix を `5.44, 5.42, 5.40, 5.38, 5.30, 5.22, 5.14` にする。
- [ ] **Step 3:** `cpanfile` を書く。runtime: `perl 5.014`、`Pod::Text`（最低バージョンは Task 5 で決める。ひとまず `'4.14'`）、`Pod::Perldoc 3.23`、`Text::ANSI::Fold 2.40`、`Term::ANSIColor::Concise 3.06`、`Text::VisualWidth::PP 0.09`。test: `Test::More 0.98`。
- [ ] **Step 4:** `t/data/ja.pod` を書く。`=encoding utf8` があり、次を含める: 途中で改行した長い日本語の段落、`B<>`/`I<>`/`C<>`/`F<>` を含む長い日本語の段落、`。」` が折り返し位置に来る段落、`=head1`〜`=head4`、日本語のタグを持つ `=item`、日本語とタブを含む verbatim。`t/data/en.pod` は ASCII だけで、同じ構造に加えて 100 文字の URL を一つ入れる。
- [ ] **Step 5:** `t/00_compile.t`（`use_ok` で二つのモジュール）を書き、`prove -l t` を実行する。期待: PASS。
- [ ] **Step 6:** `minil build` が通ることを確かめる（README.md が生成される）。コミット: `git add -A && git commit`（spec と plan も含める）。

### Task 2: 表示幅での折り返し（`wrap`、`reformat`、`item`）

**Files:**
- Modify: `lib/Pod/Text/Fancy.pm`
- Test: `t/01_wrap.t`

**Interfaces:**
- Consumes: Task 1 のテスト用 POD。
- Produces: `Pod::Text::Fancy->runin` → `4`（クラスメソッド。ToFancy が使う）。`Pod::Text::Fancy->new(%opt)` は Pod::Text のオプションに加えて `color => 0|1` を受ける（このタスクでは保存するだけ）。`$self->strip_format($text)` は ANSI シーケンスを取り除いた文字列を返す。

テスト用ヘルパ（t/ 内で定義）: `render($class, \%opt, $file)` は出力文字列を返す（`output_string` を使う）。`vwidth($line)` は ANSI を除いた表示幅を返す。

- [ ] **Step 1: 失敗するテストを書く**（`t/01_wrap.t`、すべて `color => 0, width => 40`）
  - `width`: ja.pod の出力の全行で `vwidth <= 40 + 4`。行末が `。」、）` 以外の行は `vwidth <= 40`。
  - `kinsoku`: どの行も（先頭の空白を除いて）`[。、」）]` で始まらない。
  - `wide space`: ソースで「文章\nです」と改行した箇所が、出力で「文章です」になる（空白が入らない）。en.pod の「word\nword」は「word word」のまま。
  - `ascii same as Pod::Text`: en.pod（URL の段落を除く部分）の出力が、`Pod::Text->new(width => 40)` の出力と一致する。一致しない場合は、テストを `TODO` にせず、差分を報告して止まる（spec の失敗条件に関わるため）。
  - `long word`: 100 文字の URL が、40 桁以内の行に分割される。
  - `item`: `=item 名前` に短い本文が続くとき、本文の開始桁がタグの表示幅（4）に基づいてそろう。`warnings` に "Bizarre space" が出ない（`$SIG{__WARN__}` で捕まえる）。
- [ ] **Step 2:** `prove -l t/01_wrap.t` を実行する。期待: `width`、`kinsoku`、`wide space`、`item` が FAIL。
- [ ] **Step 3: 実装する**
  - `sub runin { 4 }`
  - `wrap($self, $text)`: 784fd1e の実装を元にし、幅は `opt_width - MARGIN`（`- 1` しない）。Text::ANSI::Fold のオブジェクトは `state` でキャッシュし、`configure(width => ...)` だけを変える。各行の末尾の空白を落とす。最後は `s/\s+$/\n\n/`。幅が 0 以下なら Pod::Text::Color と同じく `whine` して `MARGIN` を無視する。
  - `reformat($self, $text)`: `SUPER::reformat` を呼ぶ前に、ワイド文字に挟まれた `[ \t]*\n[ \t]*` を消す。ワイド文字の判定には `\p{East_Asian_Width=Wide}`、`\p{East_Asian_Width=Fullwidth}` を使う。
  - `item`: Pod::Text の `item` は `length(strip_format($tag))` で幅を数え、`' ' x $tag_length` を本文の先頭と置き換える。表示幅で数えるために、`item` を上書きして `$tag_length` を `Text::VisualWidth::PP::width(strip_format($tag))` にする（SUPER の本体を写し、その 1 行だけ変える。写した旨をコメントに書く）。
  - `strip_format`: `s/\e\[[\d;]*[mK]//gr`
- [ ] **Step 4:** `prove -l t/01_wrap.t` を実行する。期待: PASS。
- [ ] **Step 5:** コミット。

### Task 3: 装飾（テーマ、colormap、quotes）

**Files:**
- Modify: `lib/Pod/Text/Fancy.pm`
- Test: `t/02_color.t`

**Interfaces:**
- Consumes: Task 2 の `wrap`、`strip_format`。
- Produces: `new` のオプション `mode => 'light'|'dark'`、`colormap => { label => spec }`、`color => 0|1`（既定 1）。`$self->color_spec($label)` → `${base}` を展開した Concise の指定文字列（`colormap` > テーマ）。`%Pod::Text::Fancy::THEME`（`light`/`dark` → `{ base => ..., label => spec }`）。

- [ ] **Step 1: 失敗するテストを書く**（`t/02_color.t`、`width => 40`）
  - `theme`: `Pod::Text::Fancy->new->color_spec('head1')` が `'L25D/<RoyalBlue>=y25;E'`。`mode => 'dark'` では `'L00D/<RoyalBlue>=y80;E'`。
  - `colormap`: `new(colormap => { head1 => 'RD' })->color_spec('head1')` が `'RD'`。存在しないラベルを渡したら `croak`（`eval` で確かめる）。
  - `decorated`: ja.pod の出力に `\e[` が含まれる。`color => 0` の出力には含まれない。
  - `balanced`: 装飾した出力の各行について、行内で開いた SGR が行末までにリセット（`\e[m`、`\e[0m`）で閉じている。
  - `nested across wrap`: `B<太字の中に C<code> がある、幅 40 を超える長い文>` の出力で、`strip_format` 後の文字列が、装飾なしの出力と一致する。各行は `balanced` を満たす。
  - `quotes`: 装飾ありでは `C<foo>` の出力に `"` が付かない。`color => 0` では `"foo"` になる。利用者が `quotes => "''"` を明示したら、装飾ありでもそれに従う。
  - `verbatim`: verbatim の行は折り返されない（ソースの行数と同じ）。各行が `balanced` を満たす。
  - `item colored tag`: `=item B<太字タグ>` に短い本文が続くとき、警告が出ず、桁がそろう。
- [ ] **Step 2:** `prove -l t/02_color.t` を実行する。期待: FAIL。
- [ ] **Step 3: 実装する**
  - `%THEME` に spec の表の値を入れる（`${base}` はリテラルのまま）。`color_spec` で `${base}` をモードのベース色に置き換える。
  - `new`: `mode`、`colormap`、`color` を取り出し、残りを `SUPER::new` に渡す。`quotes` が明示されていなければ、`color` が真のとき `'none'` を渡す。
  - `_paint($self, $label, $text)`: `color` が偽なら `$text` をそのまま返す。真なら `Term::ANSIColor::Concise::ansi_color($self->color_spec($label), $text)` を返す。
  - `cmd_head1`〜`cmd_head4`: 見出しの文字列を `_paint('headN', ...)` してから `SUPER::cmd_headN` に渡す。`cmd_b`、`cmd_i`、`cmd_f` は `_paint` だけを返す。`cmd_c` は `_paint('code', SUPER::cmd_c(...))` を返す。
  - `cmd_verbatim`: 行ごとに、左の余白より後ろを `_paint('verbatim', ...)` する（余白には背景色を敷かない）。
  - Concise の `;E`（行末まで消す）を含む指定を Text::ANSI::Fold で折り返すと、`E` が行ごとにどう扱われるかは確かめていない。`balanced` テストで崩れたら、`wrap` の後で各行に付け直す方法を検討し、採った方法をコメントに残す。
- [ ] **Step 4:** `prove -l t` を実行する。期待: すべて PASS。
- [ ] **Step 5:** コミット。

### Task 4: Pod::Perldoc::ToFancy

**Files:**
- Modify: `lib/Pod/Perldoc/ToFancy.pm`
- Test: `t/03_tofancy.t`、`t/04_perldoc.t`

**Interfaces:**
- Consumes: `Pod::Text::Fancy->new(%opt)`、`Pod::Text::Fancy->runin`。
- Produces: `Pod::Perldoc::ToFancy` は `Pod::Perldoc::BaseTo` を継承する。メソッドは `is_pageable`（1）、`write_with_binmode`（0）、`output_extension`（`'txt'`）、`alt`、`indent`、`loose`、`quotes`、`sentence`、`width`、`mode`、`color`、`colormap`、`pager_configuration`、`parse_from_file`。`width()` は決まった幅を返す。`use_color()` は 0 か 1 を返す。

- [ ] **Step 1: 失敗するテストを書く**（`t/03_tofancy.t`。`_get_stty` は `no warnings 'redefine'` で差し替える。`%ENV` は `local` にする）
  - `width explicit`: `width(50)` を呼んだら 50。
  - `width MANWIDTH`: `MANWIDTH=80` なら 80（runin を引かない）。
  - `width stty`: `MANWIDTH` がなく、stty が `columns 100` を返すなら 96（100 − runin）。
  - `width default`: どれもなければ 76。
  - `colormap`: `colormap('head1=RD')` と `colormap('bold=R')` を続けて呼ぶと、二つとも Pod::Text::Fancy に渡る。
  - `color decision`: `color(1)` を明示すると、`NO_COLOR=1` でも 1。明示がなければ、`NO_COLOR=1` で 0、`NO_COLOR=''` で（他の条件が揃えば）1、`TERM=dumb` で 0、`TERM` 未設定で 0。STDOUT が端末かどうかは `_stdout_is_tty` を差し替えて試す。
- [ ] **Step 2:** `t/04_perldoc.t` を書く: `perldoc` を `$^X -S perldoc` で探し、見つからなければ skip する。`MANWIDTH=40 PAGER=cat PERL5LIB=lib:... $^X -S perldoc -o fancy -T t/data/ja.pod` を実行し、全行が `vwidth <= 44` で、出力に「名前」の見出しが含まれる。`PERL5LIB` には既存の値を後ろに残す（`~/perl5` の依存を見つけるため）。
- [ ] **Step 3:** `prove -l t/03_tofancy.t t/04_perldoc.t` を実行する。期待: FAIL。
- [ ] **Step 4: 実装する**: ToTerm の構造を写す（`_perldoc_elem`、`pager_configuration`、`_maybe_modify_environment`、`_get_stty`、`_get_columns_from_stty`、`_get_columns_from_manwidth`、`_get_default_width`。写した旨を POD に書く）。違いは二つ。`width` で stty から得た値だけ `- Pod::Text::Fancy->runin` すること。そして `use_color` と `_stdout_is_tty`（`-t STDOUT`）を足すこと。`parse_from_file` では `mode`、`colormap`（`label=spec` を `split /=/, 2` で分けたハッシュ）、`color => $self->use_color` を Pod::Text::Fancy に渡す。
- [ ] **Step 5:** `prove -l t` を実行する。期待: すべて PASS。
- [ ] **Step 6:** コミット。

### Task 5: ドキュメント、依存の最低バージョン、仕上げ

**Files:**
- Modify: `lib/Pod/Text/Fancy.pm`、`lib/Pod/Perldoc/ToFancy.pm`（POD）、`cpanfile`、`Changes`、`README.md`（minil が生成）

- [ ] **Step 1:** Pod::Text::Fancy の POD を書く: NAME、SYNOPSIS（`perldoc -o fancy`、`PERLDOC="-o fancy -w mode:dark"`、`-w colormap:head1=RD`、クラスを直接使う例）、DESCRIPTION（表示幅、ぶら下げで幅を超える仕様、ワイド文字の間の空白を消すこと）、OPTIONS（`mode`、`colormap` とラベルの一覧と既定値、`color`、`quotes` の既定）、BUGS（`-d ファイル` に装飾が入ること）、SEE ALSO（Pod::Text、Pod::Perldoc::ToTerm、Text::ANSI::Fold、Term::ANSIColor::Concise、App::mdee）、AUTHOR、LICENSE。ToFancy の POD には、幅を決める順番と装飾するかどうかの判定を書く。
- [ ] **Step 2:** podlators の最低バージョンを決める: `wrap`、`reformat`、`item`、`strip_format`、`heading`、`MARGIN`、`opt_width`、`quotes => 'none'` が使えるバージョンを、MetaCPAN の podlators の Changes で確かめる（`metacpan-api` スキル）。確かめた根拠を Changes の 0.01 の項目か、コミットメッセージに書く。`cpanfile` を更新する。
- [ ] **Step 3:** `minil test` と `minil build` を実行する。期待: PASS。出力は、失敗も含めてそのまま報告に使う。
- [ ] **Step 4:** 手で確認する: `PERL5LIB=lib:$PERL5LIB perldoc -o fancy t/data/ja.pod` と `-w mode:dark` の出力を、`PAGER=cat` で取ってユーザに見せる。
- [ ] **Step 5:** コミット。push はしない。
