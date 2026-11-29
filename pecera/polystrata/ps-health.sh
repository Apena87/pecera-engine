#!/bin/bash
# Summary of the PolyStrata server log since the last restart: crashes, errors, finish reasons, thinking lengths.
L=~/ps-server.log
echo "crashes: $(grep -c -E 'SIGSEGV|stopped unexpectedly|ended without' $L)"
grep -E 'stopped unexpectedly|ended without|Traceback|Error' $L | tail -n 5 | cut -c1-220
echo "--- finish reasons (done lines)"
grep -oE '\((stop|length|cancel|error)[^)]*\)' $L | sort | uniq -c
echo "--- thinking lines with the largest counts"
grep -oE 'thinking: [0-9,]+ of budget [0-9,]+ \(max [0-9,]+\)' $L | sort -t' ' -k2 -n -r | uniq | head -5
echo "--- budget messages"
grep -iE 'budget (reached|spent|hit)|thinking (cut|ended)|forced' $L | tail -n 5 | cut -c1-200
echo "--- last 6 done lines"
grep 'done:' $L | tail -n 6 | cut -c1-170
