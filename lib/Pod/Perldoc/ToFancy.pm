package Pod::Perldoc::ToFancy;
use v5.14;
use warnings;

our $VERSION = "0.01";

# Modeled after Pod::Perldoc::ToTerm (Pod-Perldoc 3.28).

use parent 'Pod::Perldoc::BaseTo';

use Pod::Text::Fancy ();

sub is_pageable        { 1 }
sub write_with_binmode { 0 }
sub output_extension   { 'txt' }

sub new { return bless {}, ref($_[0]) || $_[0] }

sub alt      { shift->_perldoc_elem('alt'     , @_) }
sub indent   { shift->_perldoc_elem('indent'  , @_) }
sub loose    { shift->_perldoc_elem('loose'   , @_) }
sub quotes   { shift->_perldoc_elem('quotes'  , @_) }
sub sentence { shift->_perldoc_elem('sentence', @_) }
sub mode     { shift->_perldoc_elem('mode'    , @_) }
sub color    { shift->_perldoc_elem('_color'  , @_) }

# -w colormap:label=spec, repeatable.
sub colormap {
    my ($self, $value) = @_;
    my ($label, $spec) = split /=/, $value, 2;
    $self->{_colormap}{$label} = $spec;
}

# Width given by the user (-w width or MANWIDTH) is the desired line
# length, which run-in may exceed.  Terminal width is a physical limit,
# so leave room for run-in.
sub width {
    my $self = shift;
    return $self->_perldoc_elem('width', @_) if @_;
    $self->_perldoc_elem('width')
        || $self->_get_columns_from_manwidth
        || do {
            my $cols = $self->_get_columns_from_stty;
            $cols ? $cols - Pod::Text::Fancy->runin : 0;
        }
        || $self->_get_default_width;
}

sub use_color {
    my $self = shift;
    my $color = $self->{_color};
    return $color ? 1 : 0 if defined $color;
    return 0 if defined $ENV{NO_COLOR} and $ENV{NO_COLOR} ne '';
    return 0 if !$ENV{TERM} or $ENV{TERM} eq 'dumb';
    return 0 unless $self->_stdout_is_tty;
    return 1;
}

sub _stdout_is_tty { -t STDOUT }

# Options passed to Pod::Text::Fancy->new.
sub fancy_options {
    my $self = shift;
    my %opt = map { $_ => $self->{$_} } grep { !/^_/ } keys %$self;
    $opt{width} = $self->width;
    $opt{color} = $self->use_color;
    $opt{colormap} = { %{ $self->{_colormap} // {} } };
    return \%opt;
}

sub pager_configuration {
    my ($self, $pager, $perldoc) = @_;
    return if $perldoc->is_mswin32 || $perldoc->is_dos;
    if ($pager =~ /less/) {
        $self->_maybe_modify_environment('LESS');
    } elsif ($pager =~ /more/) {
        $self->_maybe_modify_environment('MORE');
    }
    return;
}

sub _maybe_modify_environment {
    my ($self, $name) = @_;
    $ENV{$name} = '-R' unless defined $ENV{$name};
}

sub _get_stty { `stty -a` }

sub _get_columns_from_stty {
    my $output = $_[0]->_get_stty // '';
    return $1 if $output =~ /\bcolumns\s+(\d+)/;
    return $1 if $output =~ /;\s*(\d+)\s+columns;/;
    return 0;
}

sub _get_columns_from_manwidth {
    my $self = shift;
    my $w = $ENV{MANWIDTH};
    return 0 unless defined $w;
    unless ($w =~ /\A\d+\z/ and $w > 0) {
        $self->warn("Ignoring invalid MANWIDTH ($w)\n");
        return 0;
    }
    return $w;
}

sub _get_default_width { 76 }

sub parse_from_file {
    my $self = shift;
    my %opt = %{ $self->fancy_options };
    Pod::Text::Fancy->new(%opt)->parse_from_file(@_);
}

1;
__END__

=encoding utf-8

=head1 NAME

Pod::Perldoc::ToFancy - render POD with Pod::Text::Fancy for perldoc

=head1 SYNOPSIS

    perldoc -o fancy Some::Module
    PERLDOC="-o fancy" perldoc Some::Module

=head1 DESCRIPTION

This is the formatter class used by C<perldoc -o fancy>.  It calls
L<Pod::Text::Fancy>, in the same way as L<Pod::Perldoc::ToTerm> calls
L<Pod::Text::Termcap>, on which this module is modeled.

=head2 Width

The width is decided in this order:

=over 4

=item 1. C<-w width:I<N>>

=item 2. C<MANWIDTH> environment variable

=item 3. Terminal columns given by L<stty(1)>, minus run-in width (4)

=item 4. 76

=back

The width given by the user is taken as the desired line length, which
hung characters may exceed by up to 4 columns.  The terminal columns
are a physical limit, so room for them is reserved.

=head2 Decoration

The output is decorated unless one of the following is true.  An
explicit C<-w color:0> or C<-w color:1> takes precedence over all of
them.

=over 4

=item * C<NO_COLOR> environment variable is set and not empty

=item * C<TERM> is not set, or is C<dumb>

=item * Standard output is not a terminal

=back

When the pager is B<less> or B<more>, C<-R> is set in C<LESS> or
C<MORE> unless it is already defined.

=head2 Options

C<-w> accepts the options of L<Pod::Text> (C<alt>, C<indent>, C<loose>,
C<quotes>, C<sentence>, C<width>) and of L<Pod::Text::Fancy>
(C<mode>, C<color>, C<colormap>).  C<colormap> takes
C<I<label>=I<spec>> and can be repeated.

=head1 SEE ALSO

L<Pod::Text::Fancy>, L<Pod::Perldoc>, L<Pod::Perldoc::ToTerm>

=head1 AUTHOR

Kazumasa Utashiro

=head1 LICENSE

Copyright (C) Kazumasa Utashiro.

This library is free software; you can redistribute it and/or modify
it under the same terms as Perl itself.

=cut
