pvim 0.1.18 reads supported preferences from `.vimrc` and `.pvimrc`.
The editor starts dark. Set `background=light` with `:set` or in your
configuration for light colors. Optional highlighting includes Windows
batch and PowerShell files.

pvim 0.1.17 adds optional lexical highlighting, including embedded CSS, JavaScript and JSON in HTML. Type `:syntax on` to enable it.

pvim 0.1.16 adds document tabs. Open multiple files with `pvim -p first.pl second.pl`
and switch with `gt` and `gT`. Unsaved work stays with its document.

pvim 0.1.15 fixes the Windows installation test for redirected output.
The portable `pvim.cmd` launcher also works from Windows Command Prompt.
Download it, start a stock Strawberry Perl Portable shell, and run
`pvim notes.txt`. The launcher includes the same editor as the Unix standalone
download. It uses the Windows console modules already shipped in Strawberry Perl.

Native console editing includes navigation keys, Escape, resize, shell commands,
and stdin import. Switch to Insert mode before pasting into the Windows console.
Keyboard text is ASCII, and the file store preserves the original line endings.

Windows installation tests use the default temporary directory. To run the
optional 3 GiB storage test on Windows, set `PVIM_TEST_LARGE_OFFSET=1` where the
temporary volume has enough space.
