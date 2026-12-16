#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
TERM_CHILD=1 exec bundle exec rake jobs:work
