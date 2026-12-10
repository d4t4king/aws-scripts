#!/usr/bin/perl

# Build a basic host firewall that opens only the ports listed in an allowlist.
# Listening services are reported but never opened automatically.
#
# Allowlist (default /etc/aws-scripts/allowed-ports, override with --allow):
# one "tcp:<port>" or "udp:<port>" per line; '#' starts a comment.

use strict;
use warnings;

use POSIX qw( strftime );
use IO::Interface::Simple;
use Getopt::Long;

my ($do, $show, $write, $writefile);
my $allowlist = '/etc/aws-scripts/allowed-ports';

GetOptions(
	'do'		=>	\$do,
	'show'		=>	\$show,
	'write'		=>	\$write,
	'f=s'		=>	\$writefile,
	'allow=s'	=>	\$allowlist,
) or die "Bad options.\n";

die "You must specify an operation: --do, --show, --write\n" unless $do or $show or $write;
die "You must specify a file to write to when writing.\n" if $write and not $writefile;

umask 077;	# rule backups and command files describe the host's defences

chomp(my $iptables = qx/which iptables/);
chomp(my $iptables_save = qx/which iptables-save/);

sub read_allowlist {
	my ($path) = @_;
	open my $file, '<', $path or die "Can't read port allowlist $path: $!\n";
	my @allowed;
	while (my $line = <$file>) {
		$line =~ s/#.*//s;
		$line =~ s/\s+//g;
		next if $line eq '';
		my ($protocol, $port) = $line =~ /^(tcp|udp):(\d{1,5})$/;
		die "Bad allowlist entry: $line\n" unless $protocol and $port >= 1 and $port <= 65535;
		push @allowed, [$protocol, $port];
	}
	die "Allowlist $path is empty.\n" unless @allowed;
	return @allowed;
}

# get local subnet
sub get_localnet {
	my $localnet = '';
	foreach my $interface (IO::Interface::Simple->interfaces) {
		my $address = $interface->address;
		# skip interfaces without an address, and localhost
		next if !defined($address) or $address =~ /127\.0\.0/;
		print "Interface: ".$interface->name."\nAddr: $address\nNetmask: ".$interface->netmask."\n";
		my @octets = split /\./, $address;
		$localnet = "$octets[0].$octets[1].$octets[2].0/".$interface->netmask;
	}
	return $localnet;
}

# "protocol:port" for everything bound to all IPv4 addresses
sub get_listening {
	return map { /^(tcp|udp)\s+\d+\s+\d+\s+0\.0\.0\.0:(\d+)\s/ ? "$1:$2" : () } qx/netstat -lntu4/;
}

my @allowed = read_allowlist($allowlist);
my %is_allowed = map { ("$_->[0]:$_->[1]" => 1) } @allowed;
warn "WARNING: tcp:22 is not allowed; new SSH connections will be dropped.\n" unless $is_allowed{'tcp:22'};
warn "Listening but NOT allowed: $_\n" for grep { !$is_allowed{$_} } get_listening();

my $localnet = get_localnet();
my @new = qw( -m conntrack --ctstate NEW -j ACCEPT );

# One rule list serves --show, --write and --do, so they cannot drift apart.
my @rules = (
	['-Z'],
	['-F'],
	['-N', 'LOGGING'],
	[qw( -P FORWARD DROP )],
	[qw( -A INPUT -i lo -j ACCEPT )],
	[qw( -A INPUT -m conntrack --ctstate ), 'RELATED,ESTABLISHED', qw( -j ACCEPT )],
	[qw( -A INPUT -m conntrack --ctstate INVALID -j DROP )],
	# pings: only from the local subnet when one was found
	['-A', 'INPUT', ($localnet ? ('-s', $localnet) : ()), qw( -p icmp --icmp-type 8 ), @new],
	(map { ['-A', 'INPUT', '-p', $_->[0], '--dport', $_->[1], @new] } @allowed),
	[qw( -A INPUT -j LOGGING )],
	[qw( -A LOGGING -m limit --limit 10/min -j LOG --log-prefix ), 'IPTables-Dropped: ', qw( --log-level info )],
	[qw( -A LOGGING -j DROP )],
);

my $backup = "$iptables_save > ~/basicfw_backup_".strftime("%Y%m%d%H%M%S", localtime());

if ($show or $write) {
	my @lines = ($backup, map { join ' ', map { /\s/ ? "\"$_\"" : $_ } @$_ } @rules);
	if ($write) {
		open my $file, '>', $writefile or die "There was a problem opening the file for writing: $!\n";
		print {$file} "$_\n" for @lines;
		close $file or die "Couldn't write $writefile: $!\n";
	} else {
		print "$_\n" for @lines;
	}
}

if ($do) {
	# never change rules that could not be saved first
	system($backup) == 0 or die "Couldn't back up the current rules; nothing changed.\n";
	for my $rule (@rules) {
		system($iptables, @$rule) == 0 or warn "iptables @$rule failed (status $?)\n";
	}
}
