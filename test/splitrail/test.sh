#!/bin/bash -i
set -e

source dev-container-features-test-lib

check "splitrail is on PATH" which splitrail
check "splitrail reports version" splitrail --version

reportResults
