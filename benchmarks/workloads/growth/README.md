# Power-of-two growth

Build Main.moi with -O2 and run with MOIS_MEMORY_REPORT=1. Expect exit
status zero after sixteen complete fills and drains of 32768 slots.
On macOS ARM64 this reduced peak tracked live bytes from 1573120 to
819456 with zero live bytes at exit. The two columns in paired.csv give
changed and original elapsed microseconds in alternating process order
after four warmups. The median ratio was 0.949 (95% interval 0.889–1.018).
The memory gain was reproducible. Timing was inconclusive and the worst
sample increased. The slots fixture now peaks at 1197248 tracked bytes.
