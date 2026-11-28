#!/bin/bash
# Runs the debug strata-poly under gdb; on a crash the backtrace goes to ~/gdb-crash.log, not to the server's stdout pipe.
exec gdb -q -batch -nx \
  -ex "set logging file $HOME/gdb-crash.log" -ex "set logging overwrite on" -ex "set logging redirect on" -ex "set logging enabled on" \
  -ex "handle SIGPIPE nostop noprint pass" -ex "handle SIGUSR1 nostop noprint pass" -ex "handle SIG32 nostop noprint pass" \
  -ex "set print thread-events off" -ex run -ex "bt 30" -ex "info locals" -ex "frame 2" -ex "info locals" -ex "print marks[0]@n_marks" -ex "frame 1" -ex "info locals" \
  --args $HOME/polystrata-lean/build-dbg/strata-poly "$@"
