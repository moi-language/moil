# Array slot ownership and allocation

Build Main.moi with -O2 and run with MOIS_MEMORY_REPORT=1. Expect 2610000
and zero live bytes. Each nested pair must survive all storage relocations
and pop in reverse order. The benchmark also creates 60,000 mixed-size
literal groups. The two columns in paired.csv are changed and baseline
time in microseconds, measured with elapsed.c on Darwin ARM64 using the
same e90e3d7 compiler and different runtime sources. Four warmups precede
30 alternating pairs. Peak tracked bytes fell from 1,721,664 to 1,442,880.
The median ratio was 0.680 (paired bootstrap 95% interval 0.606–0.746).
