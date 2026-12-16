#!/bin/sh
# Can the visual interview page run here? Run this before starting the server.
#
#   sh available.sh
#
# Prints "available" and exits 0, or prints one line "unavailable: <reason>" and
# exits 1. On unavailable the interview happens in the conversation, and the
# agent passes the reason on in one line.
#
# This is sh and not Python because python3 is what may be missing. It uses
# shell builtins only, so it also runs on a PATH with nothing on it.
#
# On macOS /usr/bin/python3 can be a stub that offers to install the Command Line
# Tools the moment it is run, even with --version. That prompt must never appear
# in the middle of an interview, so when python3 is that stub, `xcode-select -p`
# (which prints the tools' path or fails, and never prompts) is asked first, and
# a failure means python3 is not run at all. Any other python3 is run directly.
#
# GROUNDWORK_SYSTEM_PYTHON3 names the stub's path; it exists so the tests can
# stand in for it on a machine that has no such stub.

stub=${GROUNDWORK_SYSTEM_PYTHON3:-/usr/bin/python3}

unavailable() {
  printf 'unavailable: %s\n' "$1"
  exit 1
}

py=$(command -v python3) || unavailable "python3 is not installed"

if [ "$py" = "$stub" ] && command -v xcode-select >/dev/null 2>&1; then
  xcode-select -p >/dev/null 2>&1 \
    || unavailable "python3 is the macOS stub and the Command Line Tools are not installed"
fi

# "Python 3.9.6", or on Python 2 the same text on stderr.
version=$("$py" --version 2>&1) || unavailable "python3 does not run"
version=${version#Python }
major=${version%%.*}
minor=${version#*.}
minor=${minor%%.*}

case $major.$minor in
  *[!0-9.]* | . | .* | *.) unavailable "python3 reported a version this check cannot read" ;;
esac

if [ "$major" -lt 3 ] || { [ "$major" -eq 3 ] && [ "$minor" -lt 8 ]; }; then
  unavailable "python3 is $major.$minor and the interview page needs 3.8 or newer"
fi

echo available
