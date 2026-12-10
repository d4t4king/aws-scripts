package NeverBlock;

# Addresses that must never be firewalled. They live outside the repository:
# one IPv4 address or CIDR per line, '#' starts a comment.
# Default file: /etc/aws-scripts/never-block (override with NEVER_BLOCK_FILE).

use strict;
use warnings;

use Net::IPv4Addr qw( ipv4_in_network );

# Returns undef when the file cannot be read, so callers can refuse to block.
sub load {
	my ($class) = @_;
	my $path = $ENV{NEVER_BLOCK_FILE} // '/etc/aws-scripts/never-block';
	open my $file, '<', $path or return;
	my @networks = ('127.0.0.0/8');
	while (my $line = <$file>) {
		$line =~ s/#.*//s;
		$line =~ s/\s+//g;
		next if $line eq '';
		$line =~ m{^(?:\d{1,3}\.){3}\d{1,3}(?:/\d{1,2})?$} or die "Bad entry in $path: $line\n";
		push @networks, $line =~ m{/} ? $line : "$line/32";
	}
	return bless \@networks, $class;
}

sub contains {
	my ($self, $address) = @_;
	return scalar grep { ipv4_in_network($_, $address) } @$self;
}

1;
