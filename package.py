name = "ffmpeg"

version = "8.0.0.hh.1.1.0"

authors = [
    "FFmpeg",
]

description = """Collection of libraries and tools for processing multimedia contents"""

with scope("config") as c:
    import os

    c.release_packages_path = os.environ["HH_REZ_REPO_RELEASE_EXT"]

requires = [
    "nasm",
    "yasm",
    "x264",
    "x265",
    "libpng",
    "fontconfig",
    "freetype",
    "harfbuzz",
    "zimg",
]

private_build_requires = ["visual_studio"]

variants = []


def commands():
    env.REZ_FFMPEG_ROOT = "{root}"
    env.FFMPEG_ROOT = "{root}"
    env.FFMPEG_LOCATION = "{root}"

    # We want to make sure that REZ envs will use this ffmpeg
    # and not any one installed in the system that may be available
    # in /usr/bin. Use prepend here.
    env.PATH.prepend("{root}/bin")
    env.PATH.append("{root}/lib")


build_system = "cmake"
uuid = "repository.FFmpeg"