package Pod::Text::Fancy;
use v5.14;
use warnings;

our $VERSION = "0.01";

use parent 'Pod::Text';

use Carp;
use Text::ANSI::Fold qw(:constants);
use Text::VisualWidth::PP ();

my %FANCY_OPTION = map { $_ => 1 } qw(color);

sub new {
    my $class = shift;
    my %opt = @_;
    my %fancy = map { $_ => delete $opt{$_} } grep { exists $opt{$_} } keys %FANCY_OPTION;
    my $self = $class->SUPER::new(%opt);
    $self->{FANCY} = { color => 1, %fancy };
    return $self;
}

# Width of run-in (and run-out) for Japanese line breaking.  A line may
# exceed the folding width by this much when prohibited characters are
# hung at its end.
sub runin { 4 }

my $wide = qr/[\p{East_Asian_Width=Wide}\p{East_Asian_Width=Fullwidth}]/;

# Remove line breaks in the source between wide characters before
# Pod::Text turns them into spaces.
sub reformat {
    my $self = shift;
    local $_ = shift;
    s/(?<=$wide)[ \t]*\n[ \t]*(?=$wide)//g;
    return $self->SUPER::reformat($_);
}

sub wrap {
    my $self = shift;
    local $_ = shift;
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

Pod::Text::Fancy - Convert POD to fancy text with display-width folding

=head1 SYNOPSIS

    perldoc -o fancy Some::Module

=head1 DESCRIPTION

Pod::Text::Fancy is a subclass of L<Pod::Text>.

=head1 AUTHOR

Kazumasa Utashiro

=head1 LICENSE

Copyright (C) Kazumasa Utashiro.

This library is free software; you can redistribute it and/or modify
it under the same terms as Perl itself.

=cut
