--  Remember a test's pass, and only when it is safe to.  This package and
--  its children under src/ are the pure core: no input, no output, no clock.
--  Adacache.Shell and its children, under src/shell/, do those.

package Adacache
  with Pure, SPARK_Mode
is

end Adacache;
