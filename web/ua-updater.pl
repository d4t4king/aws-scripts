#!/usr/bin/perl

# Records the user agents found in the combined access log and classifies them.
# User agents are attacker controlled: they only ever reach the database through
# placeholders, and never through a shell.

use strict;
use warnings;

use DBI;

my $database_path = '/www/db/useragents';
my $log_path      = '/tmp/access_log';

# Ordered [type, pattern] pairs; the first match wins.
my @rules = (
	['bot',            qr/(?:[Bb]ot|Mediapartners-Google|apach0day|LinkWalker\/[0-9.]+|BPImageWalker\/[0-9.]+|AdnormCrawler|facebookexternalhit\/[0-9.]+)/],
	['malware',        qr/ZmEu/],
	['shellshock',     qr/(?:\(\)\s*\{\s*\:\;\s*\}|shellshock-scan|\(\)\{\.\;\}\;wget)/],
	['media-player',   qr/Windows-Media-Player\\?\/?[0-9.]+/],
	['automaton',      qr/^(?:[wW]get|[Hh][Tt][Tt]rack|LWP\:\:Simple\/[0-9.]* libwww-perl\/[0-9.]*|Python-httplib2\/[0-9.]+ \(gzip\)|Curl\/PHP [0-9.]+)/],
	['automaton',      qr/^(?:TrackBack.*?|java|curl|libwww-perl\/[0-9.])/],
	['unknown',        qr/(?:wispr|paros|brutus|\\?.nasl|jBrowser-WAP)/],
	['mobile',         qr/^Nokia7650/],
	['scanner',        qr/(?:webinspect|w3af\.sourceforge\.net|Mozilla\/?[0-9.]* \(Nikto\/?[0-9.]*\)|masscan\/[0-9.]+|Cloud mapping experiment)/],
	['unknown',        qr/^$/],
	['browser likely', qr/^Mozilla.*?Windows.*?Gecko.*?\sFirefox/],
	['mobile',         qr/^Mozilla.*?(?:iPad|iPhone).*?AppleWebKit.*?Gecko.*?\sMobile/],
	['mobile',         qr/^Mozilla\/?[0-9.]* \(PLAYSTATION \d+\; [0-9.]+\)/],
	['browser likely', qr/^Mozilla.*?MSIE.*?Windows NT/],
	['browser likely', qr/^Lynx \(textmode\)/],
	['mobile',         qr/^Mozilla.*?Linux.*?\s+Android.*?AppleWebKit.*?Mobile Safari/],
	['browser likely', qr/^Mozilla.*?X11.*?Gecko.*? Firefox/],
	['unknown',        qr/^\-$/],
	['bot',            qr/^Mozilla.*? Ask Jeeves/],
	['browser likely', qr/^Mozilla.*?Windows.*?AppleWebKit.*?Chrome.*?Safari/],
	['browser likely', qr/Opera\/?[0-9.]+ \(Windows NT [0-9.]+.*?\) Presto\/?[0-9.]+/],
	['unknown',        qr/^Mozilla\/?[0-9.]+( \(compatible;.*\))?$/],
	['scanner',        qr/(?:http:\/\/validator.w3.org\/services|W3C_I18n-Checker\/[0-9.]+|Validator.nu\/LV)/],
	['automaton',      qr/HTTP_Request2\/[0-9.]+ \(http:\/\/pear.php.net\/package\/http_request2\) PHP\/[0-9.]+/],
	['browser likely', qr/^Mozilla.*?Macintosh.*?Chrome.*?Safari/],
);

# Returns the matching type, or an empty string when no rule applies.
sub classify {
	my ($user_agent) = @_;
	foreach my $rule (@rules) {
		return $rule->[0] if $user_agent =~ $rule->[1];
	}
	return '';
}

my $ipv4 = qr/(?:(?:25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)\.){3}(?:25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)/;
my %hits;
open my $log, '<', $log_path or die "Couldn't access $log_path: $! \n";
while (my $line = <$log>) {
	$hits{$1}++ if $line =~ /$ipv4\s*\-\s*.*?\s*\[.*?\]\s*\".*?\"\s*\d+\s*\d+\s*\".*?\"\s*\"(.*?)\"/;
}
close $log;

# One transaction: far faster than a commit per row, and all-or-nothing.
my $database = DBI->connect("dbi:SQLite:dbname=$database_path", '', '',
	{ RaiseError => 1, PrintError => 0, AutoCommit => 0 });
$database->do('CREATE TABLE IF NOT EXISTS useragents(uas varchar(255), type varchar(255), hitcount int)');
$database->do('CREATE INDEX IF NOT EXISTS useragents_uas ON useragents(uas)');

my $add_hits = $database->prepare('UPDATE useragents SET hitcount = COALESCE(hitcount, 0) + ? WHERE uas = ?');
my $insert   = $database->prepare('INSERT INTO useragents (uas, type, hitcount) VALUES (?, ?, ?)');
foreach my $user_agent (keys %hits) {
	next if $add_hits->execute($hits{$user_agent}, $user_agent) > 0;
	$insert->execute($user_agent, classify($user_agent), $hits{$user_agent});
}

# Retry anything stored earlier without a type.
my $set_type = $database->prepare('UPDATE useragents SET type = ? WHERE uas = ?');
my $untyped  = $database->selectcol_arrayref(q{SELECT uas FROM useragents WHERE type = ''});
foreach my $user_agent (@$untyped) {
	my $type = classify($user_agent // '');
	$set_type->execute($type, $user_agent) if $type ne '';
}

$database->commit;
$database->disconnect;
