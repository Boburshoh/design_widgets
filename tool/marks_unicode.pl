#!/usr/bin/perl
use strict;
use warnings;
use File::Temp qw(tempdir);
use Unicode::UCD qw(charinfo prop_invmap);

my $source = shift // die "Usage: perl tool/marks_unicode.pl <HarfBuzz 14.3.1 source directory>/src\n";
die "Expected one HarfBuzz source directory\n" if @ARGV;
my ($unicode) = read_header("$source/hb-ucd-table.hh") =~ /description: Unicode (\d+\.\d+\.\d+)/;
my ($version) = read_header("$source/hb-version.h") =~ /#define HB_VERSION_STRING "([^"]+)"/;
die "Expected HarfBuzz 14.3.1 with Unicode 17.0.0\n"
    unless ($version // '') eq '14.3.1' && ($unicode // '') eq '17.0.0';

print "// Combining classes from HarfBuzz $version (Unicode $unicode), decompositions from Unicode ",
    Unicode::UCD::UnicodeVersion(), ".\n";
print "part of 'font_shaping.dart';\n\n";

print "const List<(int, int, int)> _combiningClassRanges = <(int, int, int)>[\n";
print combining_classes($source);
print "];\n\n";

my ($decomposition_starts, $types) = prop_invmap('Decomposition_Type');
print "const Map<int, (int, int)> _unicodeDecompositions = <int, (int, int)>{\n";
for my $i (0 .. $#$decomposition_starts - 1) {
    next unless $types->[$i] eq 'Canonical';
    for my $code ($decomposition_starts->[$i] .. $decomposition_starts->[$i + 1] - 1) {
        next if $code >= 0xAC00 && $code <= 0xD7A3; # Algorithmic Hangul.
        my @parts = split / /, charinfo($code)->{decomposition};
        die "Expected one or two canonical parts for $code" unless @parts == 1 || @parts == 2;
        printf "  0x%04X: (0x%04X, %s),\n", $code, hex($parts[0]), @parts == 2 ? "0x$parts[1]" : "0";
    }
}
print "};\n";

sub read_header {
    my ($path) = @_;
    open my $file, '<', $path or die "Cannot read $path: $!\n";
    local $/;
    return <$file>;
}

sub combining_classes {
    my ($source) = @_;
    my $work = tempdir('marks-unicode.XXXXXXXX', TMPDIR => 1, CLEANUP => 1);
    open my $program, '>', "$work/classes.cc" or die "Cannot write the class reader: $!\n";
    print $program <<'CPP';
#include <cstdio>
#include "hb-ucd-table.hh"

int main() {
    unsigned first = 0, combining_class = 0;
    for (unsigned next = 1; next <= 0x110000; ++next) {
        const unsigned value = next == 0x110000 ? 0 : _hb_ucd_ccc(next);
        if (value == combining_class) continue;
        if (combining_class) std::printf("  (0x%04X, 0x%04X, %u),\n", first, next - 1, combining_class);
        first = next;
        combining_class = value;
    }
}
CPP
    close $program or die "Cannot close the class reader: $!\n";
    system('c++', '-std=c++17', "-I$source", "$work/classes.cc", '-o', "$work/classes") == 0
        or die "Cannot compile the HarfBuzz class reader\n";
    open my $result, '-|', "$work/classes" or die "Cannot run the HarfBuzz class reader: $!\n";
    my @ranges = <$result>;
    close $result or die "The HarfBuzz class reader failed\n";
    return @ranges;
}
