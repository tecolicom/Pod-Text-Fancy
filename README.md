
# NAME

Pod::Text::Fancy - Convert POD to decorated text folded by display width

# SYNOPSIS

    perldoc -o fancy Some::Module

    PERLDOC="-o fancy" perldoc Some::Module
    PERLDOC="-o fancy -w mode:dark" perldoc Some::Module
    perldoc -o fancy -w colormap:head1=RD -w colormap:bold=R Some::Module

    use Pod::Text::Fancy;
    my $parser = Pod::Text::Fancy->new(width => 80, mode => 'dark');
    $parser->parse_from_file('file.pod');

# DESCRIPTION

**Pod::Text::Fancy** is a subclass of [Pod::Text](https://metacpan.org/pod/Pod%3A%3AText) for reading POD on a
terminal.  It does two things that Pod::Text and its subclasses
[Pod::Text::Termcap](https://metacpan.org/pod/Pod%3A%3AText%3A%3ATermcap) and [Pod::Text::Color](https://metacpan.org/pod/Pod%3A%3AText%3A%3AColor) do not.

- Folding by display width

    Text is folded by [Text::ANSI::Fold](https://metacpan.org/pod/Text%3A%3AANSI%3A%3AFold), which counts the display width of
    wide characters (Japanese, Chinese, Korean) as two columns and ignores
    ANSI terminal sequences.  Japanese text is broken according to its line
    breaking rules: prohibited characters such as `。` and `」` are not
    placed at the start of a line, but hung at the end of the previous line.
    A hung line may exceed the given width by up to 4 columns.  The width is
    the desired length of a line, and the hung characters stick out of it
    like a period written in the margin of manuscript paper.

    Line breaks in the source between two wide characters are removed,
    instead of being turned into a space.

    A paragraph without wide characters is folded at exactly the same
    places as Pod::Text does, decorated or not, and Japanese line breaking
    is not applied to it.

- Decoration

    Headings, `B<>`, `I<>`, `C<>`,
    `F<>` and verbatim paragraphs are colored with
    [Term::ANSIColor::Concise](https://metacpan.org/pod/Term%3A%3AANSIColor%3A%3AConcise).  The default colors follow those of
    [App::mdee](https://metacpan.org/pod/App%3A%3Amdee).  Since `C<>` text is colored, the quotes around
    it are omitted by default.

With `color` disabled, a document without wide characters is
formatted the same as by Pod::Text.

# OPTIONS

In addition to the options of [Pod::Text](https://metacpan.org/pod/Pod%3A%3AText), the following are accepted.
With [perldoc](https://metacpan.org/pod/perldoc), give them by the **-w** option, as in `-w mode:dark`.

- **mode** => `light` | `dark`

    Color theme for light or dark terminal background.  Default is
    `light`.

- **colormap** => { _label_ => _spec_, ... }

    Override the color of each label, in [Term::ANSIColor::Concise](https://metacpan.org/pod/Term%3A%3AANSIColor%3A%3AConcise)
    notation.  With perldoc, give `-w colormap:_label_=_spec_`, which can
    be repeated.  In a spec, `${base}` is the base color of the theme:
    `<RoyalBlue>=y25` for light and `<RoyalBlue>=y80` for dark.

        label      light                dark
        -----      -----                ----
        head1      L25D/${base};E       L00D/${base};E
        head2      L25D/${base}+y20;E   L00D/${base}-y15;E
        head3      L25DN/${base}+y20    L00DN/${base}-y15
        head4      ${base}UD            ${base}UD
        bold       D                    D
        italic     I                    I
        code       L00/L23              L25/L05
        file       I                    I
        verbatim   /L24;E               /L03;E

    An unknown label or mode is an error.

- **color** => 0 | 1

    Decorate the output or not.  Default is 1.  With 0, formatting falls
    back to Pod::Text: no escape sequences, and `*italic*` and quoted
    `"code"`.

- **quotes**

    Same as Pod::Text, but the default is `none` when decorated.

# METHODS

- **color\_spec**(_label_)

    Returns the color spec of _label_, with `${base}` expanded.

- **runin**

    Returns the width of run-in, 4.  A line can exceed the width by this
    much.

# BUGS

With `perldoc -o fancy -d file`, the output file includes escape
sequences when perldoc runs on a terminal, as with
[Pod::Perldoc::ToTerm](https://metacpan.org/pod/Pod%3A%3APerldoc%3A%3AToTerm).  Use `-w color:0`.

Verbatim paragraphs are not folded, as in Pod::Text.

# SEE ALSO

[Pod::Perldoc::ToFancy](https://metacpan.org/pod/Pod%3A%3APerldoc%3A%3AToFancy),
[Pod::Text](https://metacpan.org/pod/Pod%3A%3AText), [Pod::Text::Termcap](https://metacpan.org/pod/Pod%3A%3AText%3A%3ATermcap), [Pod::Text::Color](https://metacpan.org/pod/Pod%3A%3AText%3A%3AColor),
[Pod::Perldoc::ToTerm](https://metacpan.org/pod/Pod%3A%3APerldoc%3A%3AToTerm),
[Text::ANSI::Fold](https://metacpan.org/pod/Text%3A%3AANSI%3A%3AFold), [Term::ANSIColor::Concise](https://metacpan.org/pod/Term%3A%3AANSIColor%3A%3AConcise),
[App::mdee](https://metacpan.org/pod/App%3A%3Amdee)

# AUTHOR

Kazumasa Utashiro

# LICENSE

Copyright (C) Kazumasa Utashiro.

This library is free software; you can redistribute it and/or modify
it under the same terms as Perl itself.
