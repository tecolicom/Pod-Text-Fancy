use v5.14;
use warnings;
use Test::More 0.98;
use Pod::Perldoc::ToFancy;

my $stty = '';
our $tty = 1;
{
    no warnings 'redefine';
    *Pod::Perldoc::ToFancy::_get_stty = sub { $stty };
    *Pod::Perldoc::ToFancy::_stdout_is_tty = sub { $tty };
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

subtest 'color decision' => sub {
    local %ENV = %ENV;
    delete $ENV{NO_COLOR};
    $ENV{TERM} = 'xterm-256color';
    $tty = 1;
    is fresh->use_color, 1, 'terminal';
    { local $ENV{NO_COLOR} = 1;  is fresh->use_color, 0, 'NO_COLOR' }
    { local $ENV{NO_COLOR} = ''; is fresh->use_color, 1, 'empty NO_COLOR is ignored' }
    { local $ENV{TERM} = 'dumb'; is fresh->use_color, 0, 'TERM=dumb' }
    { delete local $ENV{TERM};   is fresh->use_color, 0, 'no TERM' }
    { local $tty = 0;            is fresh->use_color, 0, 'not a terminal' }
    {
        local $ENV{NO_COLOR} = 1;
        my $f = fresh;
        $f->color(1);
        is $f->use_color, 1, 'explicit color wins';
        $f = fresh;
        $f->color(0);
        local $ENV{NO_COLOR};
        is $f->use_color, 0, 'explicit color 0';
    }
};

done_testing;
