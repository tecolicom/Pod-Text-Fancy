use v5.14;
use warnings;
use utf8;
use Test::More 0.98;
use lib 't/lib';
use TestUtil;
use Pod::Text::Fancy;
use Encode ();

binmode Test::More->builder->$_, ':utf8' for qw(output failure_output todo_output);

# Each line must close every SGR attribute it opens.
sub balanced {
    my $line = shift;
    my $open = 0;
    while ($line =~ /\e\[([\d;]*)m/g) {
        my $p = $1;
        $open = ($p eq '' || $p eq '0') ? 0 : 1;
    }
    return !$open;
}

subtest 'theme' => sub {
    is +Pod::Text::Fancy->new->color_spec('head1'), 'L25D/<RoyalBlue>=y25;E', 'light head1';
    is +Pod::Text::Fancy->new(mode => 'dark')->color_spec('head1'), 'L00D/<RoyalBlue>=y80;E', 'dark head1';
    is +Pod::Text::Fancy->new->color_spec('code'), 'L00/L23', 'light code';
    is +Pod::Text::Fancy->new(mode => 'dark')->color_spec('verbatim'), '/L03;E', 'dark verbatim';
};

subtest 'colormap' => sub {
    is +Pod::Text::Fancy->new(colormap => { head1 => 'RD' })->color_spec('head1'), 'RD', 'override';
    ok !eval { Pod::Text::Fancy->new(colormap => { nosuch => 'R' }); 1 }, 'unknown label croaks';
    like $@, qr/nosuch/, 'error names the label';
    ok !eval { Pod::Text::Fancy->new(mode => 'nosuch'); 1 }, 'unknown mode croaks';
};

my $ja = render('Pod::Text::Fancy', { width => 40 }, 't/data/ja.pod');

subtest 'decorated' => sub {
    like $ja, qr/\e\[/, 'decorated by default';
    my $plain = render('Pod::Text::Fancy', { width => 40, color => 0 }, 't/data/ja.pod');
    unlike $plain, qr/\e\[/, 'not decorated with color => 0';
};

subtest 'balanced' => sub {
    ok balanced($_), "balanced: " . plain($_) for split /\n/, $ja;
};

subtest 'nested across wrap' => sub {
    my $pod = "=encoding utf8\n\n=pod\n\n"
        . "B<太字の中に C<code> がある、幅四十桁を超えるとても長い文です。ここまで太字>\n\n=cut\n";
    my ($color, $plain) = map {
        my $p = Pod::Text::Fancy->new(width => 40, color => $_, quotes => q(none));
        my $out = '';
        $p->output_string(\$out);
        $p->parse_string_document($pod);
        Encode::is_utf8($out) ? $out : Encode::decode('UTF-8', $out);
    } 1, 0;
    my @lines = split /\n/, $color;
    ok @lines > 1, 'wrapped';
    ok balanced($_), "balanced: " . plain($_) for @lines;
    is plain($color), $plain, 'same text as undecorated output';
};

subtest 'quotes' => sub {
    my $doc = "=pod\n\nC<foo>\n\n=cut\n";
    my $run = sub {
        my $p = Pod::Text::Fancy->new(@_);
        my $out = '';
        $p->output_string(\$out);
        $p->parse_string_document($doc);
        plain($out);
    };
    unlike $run->(), qr/"foo"/, 'no quotes when decorated';
    like $run->(color => 0), qr/"foo"/, 'quotes when not decorated';
    like $run->(quotes => "''"), qr/'foo'/, 'explicit quotes are kept';
};

subtest 'verbatim' => sub {
    my ($v) = $ja =~ /^( +\e\[[^m]*m(?:\e\[K)? *# 整形済みの段落.*?)\n\n/ms;
    my @lines = split /\n/, $v;
    is scalar(@lines), 3, 'verbatim is not folded';
    ok balanced($_), "balanced: " . plain($_) for @lines;
    like $lines[0], qr/^ {4}\e\[/, 'margin is not painted';
};

subtest 'item colored tag' => sub {
    my $out;
    my @w = warnings_of(sub {
        $out = render('Pod::Text::Fancy', { width => 40 }, 't/data/ja.pod');
    });
    is_deeply [ grep /Bizarre/, @w ], [], 'no Bizarre space warning';
    like plain($out), qr/^ {4}太字\n {8}短い説明。$/m, 'colored wide tag on its own line';
};

done_testing;
