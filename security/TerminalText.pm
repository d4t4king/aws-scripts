package TerminalText;

# Log and whois data is untrusted: escape anything that could drive a terminal.

use strict;
use warnings;

use Exporter qw( import );
our @EXPORT_OK = qw( printable );

sub printable {
	my ($text) = @_;
	($text //= '') =~ s/([^\t\x20-\x7e])/sprintf('\\x%02x', ord $1)/ge;
	return $text;
}

1;
