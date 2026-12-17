use strict;
use warnings;

@ARGV == 2 or die "Usage: perl main.pl documents.txt report.txt\n";
open my $input, '<', $ARGV[0] or die "$!\n";
my %registered;
while (my $line = <$input>) {
    for my $value (split /\s+/, $line) {
        next if $value eq '';
        $value =~ /^\d+$/ or die "Invalid document number\n";
        $registered{0 + $value} = 1;
    }
}
close $input;

sub read_number {
    my ($prompt) = @_;
    print $prompt;
    my $line = <STDIN>;
    defined $line && $line =~ /^\s*(\d+)\s*$/ or die "Invalid range\n";
    return 0 + $1;
}

my $first = read_number('First number: ');
my $last = read_number('Last number: ');
$first <= $last or die "Invalid range\n";
my @numbers = sort { $a <=> $b } grep { $_ >= $first && $_ <= $last } keys %registered;
my @missing;
my $next = $first;
for my $number (@numbers) {
    push @missing, [$next, $number - 1] if $number > $next;
    $next = $number + 1;
}
push @missing, [$next, $last] if $next <= $last;
my $total = 0;
my @lines;
for my $range (@missing) {
    my ($a, $b) = @$range;
    $total += $b - $a + 1;
    push @lines, $a == $b ? "$a" : "$a-$b";
}
my $report = "Missing numbers: $total\n" . join('', map { "$_\n" } @lines);
print $report;
open my $output, '>', $ARGV[1] or die "$!\n";
print {$output} $report;
close $output;
