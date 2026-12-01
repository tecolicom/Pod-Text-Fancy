package Pod::Text::Fancy;
use v5.14;
use warnings;

our $VERSION = "0.01";

use parent 'Pod::Text';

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
