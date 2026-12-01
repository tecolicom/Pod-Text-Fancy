use v5.14;
use warnings;
use utf8;
use Test::More 0.98;
use lib 't/lib';
use TestUtil;
use Encode ();
use File::Spec;
use Pod::Text;
use Pod::Text::Fancy;

binmode Test::More->builder->$_, ':utf8' for qw(output failure_output todo_output);

sub render_string {
    my ($class, $opt, $pod) = @_;
    my $p = $class->new(%$opt);
    my $out = '';
    $p->output_string(\$out);
    $p->parse_string_document($pod);
    return Encode::is_utf8($out) ? $out : Encode::decode('UTF-8', $out);
}

sub balanced {
    my $line = shift;
    my $open = 0;
    $open = ($1 eq '' || $1 eq '0') ? 0 : 1 while $line =~ /\e\[([\d;]*)m/g;
    return !$open;
}

# Cases found in core PODs where folding differed from Pod::Text.
my $ascii = <<'POD';
=encoding utf8

=pod

Thus C<$x E<lt> $y E<lt>= $z> behaves exactly like C<$x E<lt> $y && $y E<lt>= $z>,
assuming that S<gggg hhhh iiii jjjj kkkk> is as simple a scalar as it looks.

If you meant to make %hash refer to some other hash, see "Insecure property %s"
and "=for :formatname" or "=begin :formatname" for (?{ ... }) zero-width things.

Перенесён текст на русском языке, чтобы проверить перенос длинных слов целиком.

=cut
POD

subtest 'ascii and non-wide text folds like Pod::Text' => sub {
    for my $w (20 .. 60) {
        my $fancy = render_string('Pod::Text::Fancy', { width => $w, color => 0 }, $ascii);
        my $text  = render_string('Pod::Text', { width => $w }, $ascii);
        is $fancy, $text, "width $w" or last;
    }
};

subtest 'decorated non-wide text folds like Pod::Text' => sub {
    for my $w (20 .. 60) {
        my $fancy = render_string('Pod::Text::Fancy', { width => $w }, $ascii);
        my $text  = render_string('Pod::Text', { width => $w, quotes => 'none' }, $ascii);
        is plain($fancy), $text, "width $w" or last;
        my @bad = grep { !balanced($_) } split /\n/, $fancy;
        is scalar(@bad), 0, "balanced at width $w" or last;
    }
};

subtest 'core perlpod' => sub {
    my ($file) = grep { -f } map { File::Spec->catfile($_, 'pods', 'perlpod.pod') } @INC;
    plan skip_all => 'perlpod.pod not found' unless $file;
    my $fancy = render('Pod::Text::Fancy', { width => 78, color => 0 }, $file);
    my $text  = render('Pod::Text', { width => 78 }, $file);
    is $fancy, $text, 'same as Pod::Text';
};

subtest 'source newline next to decoration' => sub {
    my $pod = "=encoding utf8\n\n=pod\n\n途中\nB<改行>した\nB<文章>\nです。\n\n=cut\n";
    my $color = render_string('Pod::Text::Fancy', { width => 40 }, $pod);
    my $plain = render_string('Pod::Text::Fancy', { width => 40, color => 0 }, $pod);
    is plain($color), $plain, 'same text with and without color';
    like $plain, qr/途中改行した文章です。/, 'no space between wide characters';
};

subtest 'wide item tag that fits' => sub {
    my $pod = "=encoding utf8\n\n=over 8\n\n=item 名前\n\n短い。\n\n"
        . "=item B<名前>\n\n短い。\n\n=item C<foo>\n\n短い。\n\n=back\n\n=cut\n";
    for my $color (0, 1) {
        my $out;
        my @w = warnings_of(sub {
            $out = render_string('Pod::Text::Fancy', { width => 40, color => $color }, $pod);
        });
        is_deeply [ grep /Bizarre/, @w ], [], "no Bizarre space warning (color $color)";
        my @lines = grep /短い/, split /\n/, plain($out);
        is scalar(@lines), 3, "three items (color $color)";
        for (@lines) {
            my ($head) = /^(.*?)短い/;
            is TestUtil::vwidth($head), 12, "body starts at column 12: $_";
        }
    }
};



subtest 'no characters lost with zero-width and combining characters' => sub {
    my $pod = "=encoding utf8\n\n=pod\n\n"
        . "Cafe\x{301} cre\x{300}me bru\x{302}le\x{301}e, a\x{200B}b zero width, "
        . "\x{0E2A}\x{0E27}\x{0E31}\x{0E2A}\x{0E14}\x{0E35} Thai words here and "
        . "\x{0928}\x{092E}\x{0938}\x{094D}\x{0924}\x{0947} Devanagari again "
        . "B<bold Cafe\x{301} text> more.\n\n=cut\n";
    (my $want = $pod) =~ s/^=.*\n//mg;
    $want =~ s/B<(.*?)>/$1/;
    $want =~ s/\s+//g;
    for my $color (0, 1) {
        for my $w (20 .. 50) {
            (my $got = plain(render_string('Pod::Text::Fancy',
                { width => $w, color => $color }, $pod))) =~ s/\s+//g;
            is $got, $want, "width $w color $color" or last;
        }
    }
};

subtest 'paragraph starting with a space' => sub {
    my $p = Pod::Text::Fancy->new(width => 30, color => 0);
    $p->{MARGIN} = 4;
    my $text = ' (likewise between the relational operators that were described)';
    my $out = $p->_wrap_like_pod_text($text);
    ok defined $out, 'mapped to the Pod::Text layout';
    is $out, Pod::Text::wrap($p, $text), 'same as Pod::Text';
};

done_testing;
