CMAKE_MINIMUM_REQUIRED(VERSION 3.15)

include(RezBuild)
include(ExternalProject)

set(pck_name ffmpeg)
set(make_args -j$ENV{REZ_BUILD_THREAD_COUNT})

list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake/modules")

# FFmpeg has no CMake build of its own - it uses a hand-rolled shell
# "configure" script plus GNU Makefiles, so we drive those directly rather
# than passing FFmpeg's configure flags to the cmake executable.
#
# Feature set is the same on every platform; only how configure gets
# invoked differs.
set(ffmpeg_feature_flags
    --disable-doc
    --enable-gpl
    --enable-version3
    --enable-nonfree
    --enable-static
    --disable-shared    # always build static so not to conflict with Houdini's libs
    --enable-ffplay
    --enable-libx264
    --enable-libx265
    --enable-decoder=mp3
    --enable-libfontconfig
    --enable-libfreetype
    --enable-libharfbuzz
    # --enable-libzimg
)

if(WIN32)
    find_program(BASH_EXECUTABLE bash)
    find_program(MAKE_EXECUTABLE NAMES mingw32-make make)
    # Strawberry Perl ships a "pkg-config" on PATH that is a broken Perl script
    # (fails with "Can't locate Pod/Usage.pm"). Explicitly use the real pkgconf
    # binary instead of letting configure fall back to the first "pkg-config"
    # it finds on PATH.
    find_program(PKGCONF_EXECUTABLE pkgconf)

    # Convert Rez's PKG_CONFIG_PATH from Windows (;-separated) to MinGW/bash
    # format. LIST_SEPARATOR below is set to ^ so ExternalProject doesn't
    # confuse this with its own argument-list separator.
    set(BASH_PKG_CONFIG_PATH $ENV{PKG_CONFIG_PATH})
    string(REPLACE ";" "^" BASH_PKG_CONFIG_PATH "${BASH_PKG_CONFIG_PATH}")

    set(ffmpeg_configure_command
        ${CMAKE_COMMAND} -E env MSYSTEM=MINGW64 MSYS2_ARG_CONV_EXCL=*
            PKG_CONFIG_PATH=${BASH_PKG_CONFIG_PATH}
            ${BASH_EXECUTABLE} ${CMAKE_CURRENT_SOURCE_DIR}/cmake/ffmpeg_configure.sh
            <SOURCE_DIR>
            --prefix=${CMAKE_INSTALL_PREFIX}
            --pkg-config=${PKGCONF_EXECUTABLE}
            --pkg-config-flags=--static
            --toolchain=msvc
            # configure invokes cl.exe with neither /MT nor /MD, and MSVC's
            # implicit default is /MT (static CRT). x265 and every other
            # dependency here build with /MD (dynamic CRT), so without
            # this, FFmpeg's own objects - and its configure-time link
            # probes - mismatch and fail with LNK2038/unresolved __imp_*
            # CRT symbols. This is unrelated to --enable-static/
            # --disable-shared above, which still keeps FFmpeg's own libs
            # as static archives.
            --extra-cflags=-MD
            --extra-cxxflags=-MD
            ${ffmpeg_feature_flags}
    )

else()
    find_program(MAKE_EXECUTABLE make)

    set(ffmpeg_configure_command
        ${CMAKE_SOURCE_DIR}/configure
            --prefix=${CMAKE_INSTALL_PREFIX}
            --extra-libs=-lpthread
            --extra-libs=-lm
            ${ffmpeg_feature_flags}
    )
endif()

if(${REZ_BUILD_INSTALL})
    # ffbuild/common.mak wraps $(INSTALL) in a "printf 'INSTALL\t...'; install
    # ..." preamble that repeats the full prerequisite list (every header,
    # for install-lib*-headers) unless V is set - for a library like
    # libavutil with 100+ headers under a long absolute SRC_PATH, that
    # doubling pushes the recipe line past mingw32-make's internal
    # command-line limit on Windows, which silently truncates it and hands
    # `install` a corrupted argument ("target '...' is not a directory").
    # V=1 skips the preamble and keeps the line short enough to survive.
    set(install_cmd ${MAKE_EXECUTABLE} V=1 install ${make_args})
else()
    set(install_cmd "")
endif()

ExternalProject_add(
    ${pck_name}
    SOURCE_DIR ${CMAKE_SOURCE_DIR}
    PREFIX ${pck_name}
    LIST_SEPARATOR ^
    CONFIGURE_COMMAND ${ffmpeg_configure_command}
    BUILD_COMMAND ${MAKE_EXECUTABLE} ${make_args}
    INSTALL_COMMAND "${install_cmd}"
    BUILD_IN_SOURCE 0
)

# Necessary for REZ to create 'make install' target
rez_install_files(
    README.md
    DESTINATION .
)
