package Pod::Text::Fancy;
use v5.14;
use warnings;

our $VERSION = "0.01";

use parent 'Pod::Text';

use Carp;
use Text::ANSI::Fold qw(:constants);
use Text::VisualWidth::PP ();
use Term::ANSIColor::Concise qw(ansi_color);

our %THEME = (
    light => {
        base     => q(<RoyalBlue>=y25),
        head1    => q(L25D/${base};E),
        head2    => q(L25D/${base}+y20;E),
        head3    => q(L25DN/${base}+y20),
        head4    => q(${base}UD),
        bold     => q(D),
        italic   => q(I),
        code     => q(L00/L23),
        file     => q(I),
        verbatim => q(/L24;E),
    },
    dark => {
        base     => q(<RoyalBlue>=y80),
        head1    => q(L00D/${base};E),
        head2    => q(L00D/${base}-y15;E),
        head3    => q(L00DN/${base}-y15),
        head4    => q(${base}UD),
        bold     => q(D),
        italic   => q(I),
        code     => q(L25/L05),
        file     => q(I),
        verbatim => q(/L03;E),
    },
);

my %FANCY_OPTION = map { $_ => 1 } qw(color mode colormap);

sub new {
    my $class = shift;
    my %opt = @_;
    my %fancy = map { $_ => delete $opt{$_} } grep { exists $opt{$_} } keys %FANCY_OPTION;
    %fancy = (color => 1, mode => q(light), colormap => {}, %fancy);
    my $theme = $THEME{$fancy{mode}} or croak "Unknown mode: $fancy{mode}";
    for my $label (keys %{$fancy{colormap}}) {
        croak "Unknown color label: $label" if $label eq q(base) or not exists $theme->{$label};
    }
    $opt{quotes} //= q(none) if $fancy{color};
    my $self = $class->SUPER::new(%opt);
    $self->{FANCY} = \%fancy;
    return $self;
}

# Color spec of $label in Term::ANSIColor::Concise notation, with
# ${base} expanded to the base color of the mode.
sub color_spec {
    my ($self, $label) = @_;
    my $fancy = $self->{FANCY};
    my $theme = $THEME{$fancy->{mode}};
    my $spec = $fancy->{colormap}{$label} // $theme->{$label};
    $spec =~ s/\$\{base\}/$theme->{base}/g;
    return $spec;
}

sub _paint {
    my ($self, $label, $text) = @_;
    return $text unless $self->{FANCY}{color};
    return ansi_color($self->color_spec($label), $text);
}

for my $n (1 .. 4) {
    my $method = "cmd_head$n";
    my $super = Pod::Text->can($method);
    no strict q(refs);
    *{$method} = sub {
        my ($self, $attrs, $text) = @_;
        $text =~ s/\s+\z//;
        $super->($self, $attrs, $self->_paint("head$n", $text));
    };
}

# Without color, fall back to Pod::Text (e.g. *italic*).
for my $pair ([ b => 'bold' ], [ i => 'italic' ], [ f => 'file' ]) {
    my ($code, $label) = @$pair;
    my $method = "cmd_$code";
    my $super = Pod::Text->can($method);
    no strict 'refs';
    *{$method} = sub {
        my $self = shift;
        return $super->($self, @_) unless $self->{FANCY}{color};
        return $self->_paint($label => $_[1]);
    };
}

sub cmd_c {
    my $self = shift;
    return $self->_paint(code => $self->SUPER::cmd_c(@_));
}

sub cmd_verbatim {
    my ($self, $attrs, $text) = @_;
    return $self->SUPER::cmd_verbatim($attrs, $text) unless $self->{FANCY}{color};
    $self->item if defined $$self{ITEM};
    return if $text =~ /^\s*$/;
    my $margin = q( ) x $$self{MARGIN};
    $text =~ s/\s*$//;
    $text =~ s{^(.*\S.*)$}{$margin . $self->_paint(verbatim => $1)}mge;
    $self->output($text . "\n\n");
    return q();
}

# Width of run-in (and run-out) for Japanese line breaking.  A line may
# exceed the folding width by this much when prohibited characters are
# hung at its end.
sub runin { 4 }

my $wide = qr/[\p{East_Asian_Width=Wide}\p{East_Asian_Width=Fullwidth}]/;
my $esc = qr/\e\[[\d;]*[mK]/;

# Remove line breaks in the source between wide characters before
# Pod::Text turns them into spaces.  Escape sequences of decoration may
# sit between the line break and the wide characters.
sub reformat {
    my $self = shift;
    local $_ = shift;
    s/$wide(?:$esc)*\K[ \t]*\n[ \t]*(?=(?:$esc)*$wide)//g;
    return $self->SUPER::reformat($_);
}

sub wrap {
    my $self = shift;
    local $_ = shift;
    unless (/$wide/) {
        my $output = $self->_wrap_like_pod_text($_);
        return $output if defined $output;
    }
    my $spaces = ' ' x $$self{MARGIN};
    my $width = $$self{opt_width} - $$self{MARGIN};
    if ($width <= 0) {
        $self->whine($self->line_count(), 'Margin is wider than the output width');
        $spaces = '';
        $width = $$self{opt_width};
    }
    state $fold = Text::ANSI::Fold->new(
        boundary  => 'space',
        linebreak => LINEBREAK_ALL,
        runin     => runin(),
        runout    => runin(),
    );
    my @lines = $fold->configure(width => $width)->text($_)->chops;
    s/[ \t]+$// for @lines;
    my $output = join '', map { $spaces . $_ . "\n" } @lines;
    $output = $spaces unless @lines;
    $output =~ s/\s+$/\n\n/;
    return $output;
}

# Text without wide characters is folded at the same places as Pod::Text
# does: compute them by Pod::Text::wrap on the text without escape
# sequences, then cut the decorated text there with Text::ANSI::Fold,
# which closes and reopens the attributes on each line.  Fold cuts by
# display width, so the pieces are given in display width, and each
# piece is checked against the layout.  Returns undef when the layout can
# not be mapped back to the text, and the caller folds it by itself.
sub _wrap_like_pod_text {
    my ($self, $text) = @_;
    return undef if $$self{opt_width} - $$self{MARGIN} <= 0;
    my $plain = $self->strip_format($text);
    my $spaces = ' ' x $$self{MARGIN};
    my @content = map { s/^\Q$spaces\E//r } split /\n/, Pod::Text::wrap($self, $plain);
    my ($pos, @expect) = (0);
    for my $c (@content) {
        # Pod::Text keeps leading white space in the first line.
        my ($ws) = $pos ? substr($plain, $pos) =~ /^([ \t\n]*)/ : ('');
        return undef if substr($plain, $pos + length $ws, length $c) ne $c;
        push @expect, $ws, $c;
        $pos += length($ws) + length($c);
    }
    my @widths = map { Text::VisualWidth::PP::width($_) } @expect;
    my @pieces = Text::ANSI::Fold->new->text($text)->chops(width => \@widths);
    return undef if @pieces != @expect;
    for my $i (0 .. $#pieces) {
        return undef if $self->strip_format($pieces[$i]) ne $expect[$i];
    }
    my @lines = @pieces[ grep { $_ % 2 } 0 .. $#pieces ];
    # Build the output as Pod::Text::wrap does, with the rest of the
    # text (trailing white space) after the last line.
    my $output = join "\n", map { $spaces . $_ } @lines;
    $output = $spaces unless @lines;
    $output .= substr($plain, $pos);
    $output =~ s/\s+$/\n\n/;
    return $output;
}

sub strip_format {
    my ($self, $text) = @_;
    $text =~ s/\e\[[\d;]*[mK]//g;
    return $text;
}

# Copied from Pod::Text 6.1.1 item(), changing only how the length of
# the tag is measured: use the display width instead of length().
sub item {
    my ($self, $text) = @_;
    my $tag = $$self{ITEM};
    unless (defined $tag) {
        carp "Item called without tag";
        return;
    }
    undef $$self{ITEM};

    my $indent = $$self{INDENTS}[-1] // $$self{opt_indent};
    my $margin = ' ' x $$self{opt_margin};
    my $tag_length = Text::VisualWidth::PP::width($self->strip_format($tag));
    my $fits = ($$self{MARGIN} - $indent >= $tag_length + 1);

    if (!$text || $text =~ /^\s+$/ || !$fits) {
        my $realindent = $$self{MARGIN};
        $$self{MARGIN} = $indent;
        my $output = $self->reformat($tag);
        $output =~ s/^$margin /$margin:/ if ($$self{opt_alt} && $indent > 0);
        $output =~ s/\n*$/\n/;
        $output .= "\n" if $text && $text =~ /^\s*$/;
        $self->output($output);
        $$self{MARGIN} = $realindent;
        $self->output($self->reformat($text)) if ($text && $text =~ /\S/);
    } else {
        my $space = ' ' x $indent;
        $space =~ s/^$margin /$margin:/ if $$self{opt_alt};
        $text = $self->reformat($text);
        $text =~ s/^$margin /$margin:/ if ($$self{opt_alt} && $indent > 0);
        my $tagspace = ' ' x $tag_length;
        $text =~ s/^($space)$tagspace/$1$tag/ or warn "Bizarre space in item";
        $self->output($text);
    }
}

1;
__END__

=encoding utf-8

=head1 NAME

Pod::Text::Fancy - Convert POD to decorated text folded by display width

=head1 SYNOPSIS

    perldoc -o fancy Some::Module

    PERLDOC="-o fancy" perldoc Some::Module
    PERLDOC="-o fancy -w mode:dark" perldoc Some::Module
    perldoc -o fancy -w colormap:head1=RD -w colormap:bold=R Some::Module

    use Pod::Text::Fancy;
    my $parser = Pod::Text::Fancy->new(width => 80, mode => 'dark');
    $parser->parse_from_file('file.pod');

=head1 DESCRIPTION

B<Pod::Text::Fancy> is a subclass of L<Pod::Text> for reading POD on a
terminal.  It does two things that Pod::Text and its subclasses
L<Pod::Text::Termcap> and L<Pod::Text::Color> do not.

=over 4

=item Folding by display width

Text is folded by L<Text::ANSI::Fold>, which counts the display width of
wide characters (Japanese, Chinese, Korean) as two columns and ignores
ANSI terminal sequences.  Japanese text is broken according to its line
breaking rules: prohibited characters such as C<。> and C<」> are not
placed at the start of a line, but hung at the end of the previous line.
A hung line may exceed the given width by up to 4 columns.  The width is
the desired length of a line, and the hung characters stick out of it
like a period written in the margin of manuscript paper.

Line breaks in the source between two wide characters are removed,
instead of being turned into a space.

A paragraph without wide characters is folded at exactly the same
places as Pod::Text does, decorated or not, and Japanese line breaking
is not applied to it.

=item Decoration

Headings, C<BE<lt>E<gt>>, C<IE<lt>E<gt>>, C<CE<lt>E<gt>>,
C<FE<lt>E<gt>> and verbatim paragraphs are colored with
L<Term::ANSIColor::Concise>.  The default colors follow those of
L<App::mdee>.  Since C<CE<lt>E<gt>> text is colored, the quotes around
it are omitted by default.

=back

With C<color> disabled, a document without wide characters is
formatted the same as by Pod::Text.

=head1 OPTIONS

In addition to the options of L<Pod::Text>, the following are accepted.
With L<perldoc>, give them by the B<-w> option, as in C<-w mode:dark>.

=over 4

=item B<mode> => C<light> | C<dark>

Color theme for light or dark terminal background.  Default is
C<light>.

=item B<colormap> => { I<label> => I<spec>, ... }

Override the color of each label, in L<Term::ANSIColor::Concise>
notation.  With perldoc, give C<-w colormap:I<label>=I<spec>>, which can
be repeated.  In a spec, C<${base}> is the base color of the theme:
C<< <RoyalBlue>=y25 >> for light and C<< <RoyalBlue>=y80 >> for dark.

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

=item B<color> => 0 | 1

Decorate the output or not.  Default is 1.  With 0, formatting falls
back to Pod::Text: no escape sequences, and C<*italic*> and quoted
C<"code">.

=item B<quotes>

Same as Pod::Text, but the default is C<none> when decorated.

=back

=head1 METHODS

=over 4

=item B<color_spec>(I<label>)

Returns the color spec of I<label>, with C<${base}> expanded.

=item B<runin>

Returns the width of run-in, 4.  A line can exceed the width by this
much.

=back

=head1 BUGS

With C<perldoc -o fancy -d file>, the output file includes escape
sequences when perldoc runs on a terminal, as with
L<Pod::Perldoc::ToTerm>.  Use C<-w color:0>.

Verbatim paragraphs are not folded, as in Pod::Text.

=head1 SEE ALSO

L<Pod::Perldoc::ToFancy>,
L<Pod::Text>, L<Pod::Text::Termcap>, L<Pod::Text::Color>,
L<Pod::Perldoc::ToTerm>,
L<Text::ANSI::Fold>, L<Term::ANSIColor::Concise>,
L<App::mdee>

=head1 AUTHOR

Kazumasa Utashiro

=head1 LICENSE

Copyright (C) Kazumasa Utashiro.

This library is free software; you can redistribute it and/or modify
it under the same terms as Perl itself.

=cut
