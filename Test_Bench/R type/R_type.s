addi t0, x0, 10
addi t1, x0, 2
addi t2, x0, 5
addi t3, x0, 22 
addi t4, x0, 13 
addi t5, x0, -10     # Số âm

# Các lệnh R-type
add t0, t0, t1   # t0 = 10 + 2 = 12
sub t1, t0, t2   # t1 = 12 - 5 = 7
xor t2, t3, t4   # t2 = 22 ^ 13 = 27
or t3, t3, t4    # t3 = 22 | 13 = 31
and t4, t3, t4   # t4 = 31 & 13 = 13
sll t5, t0, t1   # t5 = 12 << 7 = 1536
srl t5, t5, t1   # t5 = 1536 >> 7 = 12
sra t5, t5, t1   # t5 = 12 >>> 7 = 0
slt t6, t1, t2   # t6 = (7 < 27) = 1
sltu t6, t2, t1  # t6 = (27 < 7) = 0

# 00A00293
# 00200313
# 00500393
# 01600E13
# 00D00E93
# FF600F13
# 006282B3
# 40728333
# 01DE43B3
# 01DE6E33
# 01DE7EB3
# 00629F33
# 006F5F33
# 406F5F33
# 00732FB3
# 0063BFB3