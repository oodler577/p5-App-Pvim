use 5.010;
use strict;
use warnings;
use File::Copy qw(copy);
use File::Spec;
use File::Temp qw(tempdir);
use FindBin;
use Win32::API;
use Win32API::File ();

sub api {
    my ($name, $signature) = @_;
    my $call = Win32::API->new('kernel32', $name, $signature, 'I')
        or die "Cannot bind $name: $^E\n";
    return $call;
}

# Keep CI's log stream open while giving the tested child an actual console.
open my $log, '>&', \*STDOUT or die $!;
my $allocate = api('AllocConsole', '');
my $detach = api('FreeConsole', '');
$detach->Call;
$allocate->Call or die "AllocConsole: $^E\n";
open my $in, '+<', 'CONIN$' or die "CONIN: $!\n";
open my $out, '+<', 'CONOUT$' or die "CONOUT: $!\n";
my $input = Win32API::File::GetOsFHandle($in);
my $output = Win32API::File::GetOsFHandle($out);
open STDIN, '<&', $in or die $!;
open STDOUT, '>&', $out or die $!;
my $set_std_handle = api('SetStdHandle', 'IN');
$set_std_handle->Call(0xfffffff6, Win32API::File::GetOsFHandle(\*STDIN)) or die "SetStdHandle stdin: $^E\n";
$set_std_handle->Call(0xfffffff5, Win32API::File::GetOsFHandle(\*STDOUT)) or die "SetStdHandle stdout: $^E\n";
my $get_mode = api('GetConsoleMode', 'NP');
my $write_input = api('WriteConsoleInputW', 'NPIP');

sub mode {
    my ($handle) = @_;
    my $flags = pack('V', 0);
    $get_mode->Call($handle, $flags) or die "GetConsoleMode: $^E\n";
    return unpack('V', $flags);
}

sub key {
    my ($char, $vk, $repeat) = @_;
    return pack('v x2 V v4 V', 1, 1, $repeat || 1, $vk || 0, 0, $char, 0);
}

sub queue {
    my (@events) = @_;
    my $records = join '', @events;
    my $written = pack('V', 0);
    $write_input->Call($input, $records, scalar @events, $written)
        && unpack('V', $written) == @events or die "WriteConsoleInputW: $^E\n";
}

my $dir = tempdir('pvim console XXXXXXXX', TMPDIR => 1, CLEANUP => 1);
my $original = File::Spec->rel2abs('.');
copy("$FindBin::Bin/../dist/pvim.cmd", "$dir/pvim.cmd") or die $!;
chdir $dir or die $!;
open my $fixture, '>:raw', 'notes file.txt' or die $!;
print {$fixture} "one\r\ntwo\r\n";
close $fixture or die $!;
system('cmd.exe /d /c pvim.cmd --version') == 0 or die "Cannot start pvim.cmd: $?\n";
my ($initial_in, $initial_out) = (mode($input), mode($output));
# i, XXX (one repeated event), left, A, Esc, undo, redo, search, save and quit.
queue(key(ord 'i'), key(ord('X'), 0, 3), key(0, 0x25), key(ord 'A'),
    key(27, 0x1b), map(key(ord $_), split //, "u\x12/two\r:wq\r"));
system('cmd.exe /d /c pvim.cmd "notes file.txt"') == 0
    or die "Interactive pvim.cmd failed: $?\n";
sprintf("%x\/%x", mode($input), mode($output)) eq sprintf("%x\/%x", $initial_in, $initial_out)
    or die sprintf("Console modes changed after pvim quit (input %x to %x, output %x to %x)\n", $initial_in, mode($input), $initial_out, mode($output));
open my $result, '<:raw', 'notes file.txt' or die $!;
{ local $/; <$result> eq "XXAXone\r\ntwo\r\n" or die "Unexpected console edit\n" }
close $result or die $!;

copy("notes file.txt", "notes.txt") or die $!;
queue(map(key(ord $_), split //, ":w imported.txt\r:q\r"));
open my $batch, '>:raw', 'pipe-test.cmd' or die $!;
print {$batch} "\@type notes.txt | pvim.cmd - 2>pipe-errors.txt\r\n";
close $batch or die $!;
my $pipe_status = system('cmd.exe /d /c pipe-test.cmd');
if ($pipe_status) {
    open my $errors, '<', 'pipe-errors.txt' or die "Pipe test failed ($pipe_status): $!\n";
    local $/;
    die "Pipe test failed ($pipe_status): ", <$errors>;
}
open $result, '<:raw', 'imported.txt' or die $!;
{ local $/; <$result> eq "XXAXone\r\ntwo\r\n" or die "Unexpected console import\n" }
close $result or die $!;
sprintf("%x\/%x", mode($input), mode($output)) eq sprintf("%x\/%x", $initial_in, $initial_out)
    or die sprintf("Console modes changed after piped pvim quit (input %x to %x, output %x to %x)\n", $initial_in, mode($input), $initial_out, mode($output));
chdir $original or die $!;
print {$log} "Native cmd.exe edit, save, pipe import and mode restoration passed.\n";
