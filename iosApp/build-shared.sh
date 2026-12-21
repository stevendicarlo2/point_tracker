#!/bin/sh
# Xcode build phase: builds the Kotlin `shared` framework for the current SDK/configuration.
set -e

if [ "YES" = "$OVERRIDE_KOTLIN_BUILD_IDE_SUPPORTED" ]; then
  echo "Skipping Gradle build: OVERRIDE_KOTLIN_BUILD_IDE_SUPPORTED=YES"
  exit 0
fi

# Xcode does not inherit the shell environment, so locate a JDK if JAVA_HOME is unset.
if [ -z "$JAVA_HOME" ]; then
  JAVA_HOME="$(/usr/libexec/java_home 2>/dev/null || true)"
fi
if [ -z "$JAVA_HOME" ] && [ -d /opt/homebrew/opt/openjdk@21 ]; then
  JAVA_HOME="/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home"
fi
if [ -z "$JAVA_HOME" ]; then
  echo "error: No JDK found. Install JDK 17+ (e.g. 'brew install openjdk@21') or set JAVA_HOME." >&2
  exit 1
fi
export JAVA_HOME

cd "$SRCROOT/.."
./gradlew :shared:embedAndSignAppleFrameworkForXcode
