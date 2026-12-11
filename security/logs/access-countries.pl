#!/usr/bin/perl -w

use strict;
use warnings;

use DBI;
use Geo::IP::PurePerl;
use Data::Dumper;
use Term::ANSIColor;
use Getopt::Long qw( :config no_ignore_case bundling );

my ($help, $verbose, $log);
$verbose = 0;
GetOptions(
	'h|help'		=>	\$help,
	'v|verbose+'	=>	\$verbose,
	'l|log=s'		=>	\$log,
);

#my $access = '/var/log/nginx/access.log';
my $access;
if (defined($log)) {
	$access = $log;
} else {
	$access = '/tmp/access_log';
}
my (%ips,%ccs,%cns);
my $gip = Geo::IP::PurePerl->new(GEOIP_STANDARD);
my $hostname = `hostname -f`;
chomp($hostname);

open IN, "<$access" or die "Couldn't open access log: $! \n";
while (my $line = <IN>) {
	chomp($line);
	next if ($line =~ /^$/);
	my @fields = split(/\s+/, $line);
	my $ip = $fields[0];
	$ips{$ip}++;
	my $cc = $gip->country_code_by_addr($ip);
	next if ((!defined($cc)) || ($cc eq ""));
	$ccs{$cc}{$ip}++;
	$cns{$cc} = $gip->country_name_by_addr($ip);
}
close IN;

# update the database
#system("wget -O /tmp/GeoIP.dat.gz http://geolite.maxmind.com/download/geoip/database/GeoLiteCountry/GeoIP.dat.gz > /dev/null 2>&1");
#system("gzip -d /tmp/GeoIP.dat.gz");
#system("cp -vf /tmp/GeoIP.dat /usr/local/share/GeoIP/");

# Log fields are untrusted: they reach SQL only through placeholders, never a shell.
my $database_path = '/www/db/countries.db';
my $database = DBI->connect("dbi:SQLite:dbname=$database_path", '', '',
	{ RaiseError => 1, PrintError => 0, AutoCommit => 0 });
$database->do('CREATE TABLE IF NOT EXISTS countries (ip varchar(255), country_code varchar(4), country_name varchar(255), hitcount INTEGER)');
$database->do('CREATE INDEX IF NOT EXISTS countries_ip ON countries(ip)');
my $add_hits = $database->prepare('UPDATE countries SET hitcount = COALESCE(hitcount, 0) + ? WHERE ip = ?');
my $insert = $database->prepare('INSERT INTO countries (ip, country_code, country_name, hitcount) VALUES (?, ?, ?, ?)');

sub escape_html {
	my ($text) = @_;
	my %entities = ('&' => '&amp;', '<' => '&lt;', '>' => '&gt;', '"' => '&quot;');
	$text =~ s/([&<>"])/$entities{$1}/g;
	return $text;
}

# The report is built in memory, so no temporary file is needed.
my $report = '';
open OMAIL, '>', \$report or die "Couldn't buffer the report: $! \n";
print OMAIL <<EOF;
<html><body>
<table border="1">
EOF
foreach my $code ( sort(keys(%ccs)) ) {
	print OMAIL "<tr><td>$code</td><td>$cns{$code}</td><td>&nbsp;</td></tr>\n";
	foreach my $ip ( keys(%{$ccs{$code}}) ) {
		next if ($ip eq "");
		my $hit_count = $ccs{$code}{$ip};
		print OMAIL "<tr><td>&nbsp;</td><td>", escape_html($ip), "</td><td>$hit_count</td></tr>\n";
		if ($add_hits->execute($hit_count, $ip) > 0) {
			print "===> updated $ip <===\n" if ($verbose);
		} else {
			$insert->execute($ip, $code, $cns{$code}, $hit_count);
			print "===< inserted $ip >===\n" if ($verbose);
		}
	}
}
$database->commit;
$database->disconnect;

print OMAIL <<EOF;
</table>
EOF
close OMAIL;

# The recipient is configuration, not code. The list-form pipe avoids a shell.
my $recipient = $ENV{REPORT_RECIPIENT}
	or die "REPORT_RECIPIENT is not set: database updated, report not mailed.\n";
open my $mail, '|-', 'mail', '-s', "IP Countries: $hostname", '-a', 'Content-Type: text/html', $recipient
	or die "Couldn't run mail: $! \n";
print {$mail} $report;
close $mail or die "mail failed (status $?) \n";
