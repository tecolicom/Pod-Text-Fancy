use v5.14;
use warnings;
use utf8;
use Test::More 0.98;
use lib 't/lib';
use TestUtil;
use Encode ();
use File::Spec;

binmode Test::More->builder->$_, ':utf8' for qw(output failure_output todo_output);

my ($perldoc) = grep { -f } map { File::Spec->catfile($_, 'perldoc') }
    File::Spec->path;
plan skip_all => 'perldoc not found' unless $perldoc;

local $ENV{MANWIDTH} = 40;
local $ENV{PAGER} = 'cat';
local $ENV{PERLDOC} = '';
local $ENV{PERL5LIB} = join ':', File::Spec->rel2abs('lib'),
    grep { defined } $ENV{PERL5LIB};

my $out = qx{$^X $perldoc -o fancy -T t/data/ja.pod 2>&1};
$out = Encode::decode('UTF-8', $out);

like plain($out), qr/^名前/m, 'heading is shown';
(my $text = $out) =~ s/^ +(?:\e\[[^m]*m)?(?:\e\[K)? *# 整形済みの段落.*//ms;
for (split /\n/, $text) {
    ok vwidth($_) <= 40 + 4, "within MANWIDTH + runin: " . plain($_);
}

done_testing;
