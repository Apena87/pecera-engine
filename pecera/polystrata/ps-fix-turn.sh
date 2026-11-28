#!/bin/bash
# Workaround for the checkpoint crash: put the "last turn" checkpoint on a multiple of --prompt-cache-every, so a long
# read is never split into a 16-row call followed by a 2032-row one (the call that crashed in moe_rows with expert id 128).
# Applied on a local branch over fd9486a, then the debug and release engines are rebuilt. Log: ~/build-fix.log
cd ~/polystrata-lean || exit 1
git revert --abort 2>/dev/null; git reset -q --hard
git checkout -q -B pecera/turn-checkpoint-align fd9486a
python3 - <<'EOF'
p = 'engine/src/poly/conversations.hpp'
s = open(p).read()
old = "    void turn_at(int64_t at) { turn_ = at; }"
new = ("    void turn_at(int64_t at) {\n"
       "        // pecera: on a multiple of `every`, so the read around it is not split into a short call and an uneven one\n"
       "        // (a 16-row call then a 2032-row one crashed the engine in moe_rows, expert id 128)\n"
       "        turn_ = o_.every > 0 ? at - at % o_.every : at;\n"
       "    }")
assert s.count(old) == 1, 'turn_at not found'
open(p, 'w').write(s.replace(old, new))
print('patched')
EOF
git -c user.name=pecera -c user.email=pecera@localhost commit -q -am "poly: align the last-turn checkpoint to --prompt-cache-every (avoids a crash on uneven read calls)"
git log --oneline -1
export PATH=/usr/local/cuda-12.5/bin:$PATH
{ cmake --build build-dbg --target strata-poly -j16 && cmake --build build --target strata-poly -j16; echo "EXIT $?"; } > ~/build-fix.log 2>&1
tail -n 1 ~/build-fix.log
