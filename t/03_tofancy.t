use v5.14;
use warnings;
use Test::More 0.98;
use Pod::Perldoc::ToFancy;

my $stty = '';
{
    no warnings 'redefine';
    *Pod::Perldoc::ToFancy::_get_stty = sub { $stty };
}

sub fresh { Pod::Perldoc::ToFancy->new }

subtest 'width' => sub {
    local $ENV{MANWIDTH};
    delete $ENV{MANWIDTH};
    $stty = '';
    my $f = fresh;
    $f->width(50);
    is $f->width, 50, 'explicit';
    {
        local $ENV{MANWIDTH} = 80;
        $stty = 'speed 9600 baud; 24 rows; 100 columns;';
        is fresh->width, 80, 'MANWIDTH is used as is';
    }
    $stty = 'speed 9600 baud; 24 rows; 100 columns;';
    is fresh->width, 96, 'stty columns minus runin';
    $stty = '';
    is fresh->width, 76, 'default';
};

subtest 'colormap' => sub {
    my $f = fresh;
    $f->colormap('head1=RD');
    $f->colormap('bold=R');
    is_deeply $f->fancy_options->{colormap}, { head1 => 'RD', bold => 'R' }, 'accumulated';
};

subtest 'theme and NO_COLOR' => sub {
    local %ENV = %ENV;
    delete $ENV{NO_COLOR};
    is fresh->fancy_options->{theme}, undef, 'no theme by default';
    my $f = fresh;
    $f->theme('dark');
    is $f->fancy_options->{theme}, 'dark', 'theme is passed';
    {
        local $ENV{TERM} = 'dumb';
        is $f->fancy_options->{theme}, 'dark', 'decorated even with TERM=dumb';
    }
    { local $ENV{NO_COLOR} = 1;  is $f->fancy_options->{theme}, undef, 'NO_COLOR disables the theme' }
    { local $ENV{NO_COLOR} = ''; is $f->fancy_options->{theme}, 'dark', 'empty NO_COLOR is ignored' }
};

done_testing;
