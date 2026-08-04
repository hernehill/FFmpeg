#!/usr/bin/env bash
# Runs FFmpeg's configure, then rewrites the POSIX-style SRC_PATH it records
# (from bash's own pwd, e.g. /c/Users/...) to a native Windows path (C:/Users/...).
# A non-MSYS make (e.g. a standalone mingw-w64 toolchain's mingw32-make) can't
# translate /c/... and fails trying to open the generated Makefile's
# "include $(SRC_PATH)/Makefile" with a misleading "No such file or directory",
# even though the path is correct.
set -e

src_dir="$1"
shift

"$src_dir/configure" "$@"

if command -v cygpath >/dev/null 2>&1; then
    win_src_dir="$(cygpath -m "$src_dir")"
    sed -i "s#^include .*#include ${win_src_dir}/Makefile#" Makefile
    sed -i "s#^SRC_PATH=.*#SRC_PATH=${win_src_dir}#" ffbuild/config.mak
fi

# For the msvc toolchain, CCDEP/CXXDEP run cl's -showIncludes output through
# `awk '... gsub(/\\/, "/") ...'` to turn backslashes into forward slashes.
# GNU Make's Windows child-process spawning silently collapses that literal
# "\\" to a single "\" between echoing the recipe and actually running it,
# which leaves awk with an unterminated regex ("gsub(/\/, ...)") and a
# syntax error. Building the backslash from its character code instead of
# writing it literally sidesteps the corruption.
sed -i 's#gsub(/\\\\/, "/")#gsub(sprintf("%c%c",92,92), "/")#g' ffbuild/config.mak

# configure probes response-file support for lib.exe/link.exe by testing
# "@/dev/null" as a response file. /dev/null isn't a real path to a native
# (non-MSYS) tool, so the probe fails and RESPONSE_FILES gets set to "no"
# even though lib.exe/link.exe genuinely support response files. Without
# them, the archive/link step passes every object file (hundreds, for the
# bigger libs) directly on the command line; mingw32-make runs recipes
# through cmd.exe, whose ~8191-char command-line limit truncates that
# mid-argument, leaving link.exe fed a stray fragment like "lib" as a bogus
# input file ("LINK : fatal error LNK1181: cannot open input file 'lib'").
# Force it on.
sed -i 's#^RESPONSE_FILES=.*#RESPONSE_FILES=yes#' ffbuild/config.mak
