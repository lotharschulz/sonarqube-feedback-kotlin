# shellcheck shell=bash
# Sourced by verify.sh and stop-verify.sh so both see the same JDK.
# An already set JAVA_HOME wins (CI, Linux, other install locations).
export JAVA_HOME="${JAVA_HOME:-/Library/Java/JavaVirtualMachines/temurin-27.jdk/Contents/Home}"
