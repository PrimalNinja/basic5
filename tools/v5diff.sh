#!/bin/sh
# shows a test's expected and BASIC5 output side by side (lines that differ)
t=$1; d=${2:-v5}
e=test/expected/$t.txt; [ -f test/expected5/$t.txt ] && e=test/expected5/$t.txt
diff <(grep -v '^ram ' $e) <(grep -v '^ram ' test/out/$d/$t.txt) | head -${3:-40}
