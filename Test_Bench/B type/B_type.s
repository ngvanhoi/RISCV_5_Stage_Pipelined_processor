addi t0, x0, 10           # t0 = 10
addi t1, x0, 5            # t1 = 5
addi t2, x0, -8           # t2 = -8
addi t3, x0, 0            # t3 = 0
addi t4, x0, 0            # t4 = 0 (Bộ đếm các nhánh thành công)

# 1. Kiểm tra beq (Branch Equal)
beq t0, t0, beq_taken     # t0 == t0, nhánh này sẽ được thực hiện
addi t3, t3, 1            # Dòng này sẽ bị bỏ qua

beq_taken:
addi t4, t4, 1            # t4 = 1

beq t0, t1, beq_not_taken # t0 != t1, nhánh này sẽ không được thực hiện
addi t3, t3, 1            # Dòng này sẽ được thực hiện

beq_not_taken:
addi t4, t4, 1            # t4 = 2

# 2. Kiểm tra bne (Branch Not Equal)
bne t0, t1, bne_taken     # t0 != t1, nhánh này sẽ được thực hiện
addi t3, t3, 1            # Dòng này sẽ bị bỏ qua

bne_taken:
addi t4, t4, 1            # t4 = 3

bne t0, t0, bne_not_taken # t0 == t0, nhánh này sẽ không được thực hiện
addi t3, t3, 1            # Dòng này sẽ được thực hiện

bne_not_taken:
addi t4, t4, 1            # t4 = 4

# 3. Kiểm tra blt (Branch Less Than - Signed)
blt t1, t0, blt_taken     # t1 < t0, nhánh này sẽ được thực hiện
addi t3, t3, 1            # Dòng này sẽ bị bỏ qua

blt_taken:
addi t4, t4, 1            # t4 = 5

blt t0, t1, blt_not_taken # t0 không nhỏ hơn t1, nhánh này sẽ không được thực hiện
addi t3, t3, 1            # Dòng này sẽ được thực hiện

blt_not_taken:
addi t4, t4, 1            # t4 = 6

# 4. Kiểm tra bge (Branch Greater than or Equal - Signed)
bge t0, t1, bge_taken     # t0 >= t1, nhánh này sẽ được thực hiện
addi t3, t3, 1            # Dòng này sẽ bị bỏ qua

bge_taken:
addi t4, t4, 1            # t4 = 7

bge t1, t0, bge_not_taken # t1 không lớn hơn hoặc bằng t0, nhánh này sẽ không được thực hiện
addi t3, t3, 1            # Dòng này sẽ được thực hiện

bge_not_taken:
addi t4, t4, 1            # t4 = 8

# 5. Kiểm tra bltu (Branch Less Than - Unsigned)
bltu t1, t0, bltu_taken   # t1 < t0 (unsigned), nhánh này sẽ được thực hiện
addi t3, t3, 1            # Dòng này sẽ bị bỏ qua

bltu_taken:
addi t4, t4, 1            # t4 = 9

bltu t2, t1, bltu_not_taken # t2 (-8) không nhỏ hơn t1 (5) khi không dấu, nhánh này sẽ không được thực hiện
addi t3, t3, 1            # Dòng này sẽ được thực hiện

bltu_not_taken:
addi t4, t4, 1            # t4 = 10

# 6. Kiểm tra bgeu (Branch Greater than or Equal - Unsigned)
bgeu t0, t1, bgeu_taken   # t0 >= t1 (unsigned), nhánh này sẽ được thực hiện
addi t3, t3, 1            # Dòng này sẽ bị bỏ qua

bgeu_taken:
addi t4, t4, 1            # t4 = 11

bgeu t2, t1, bgeu_taken2  # t2 (-8) lớn hơn t1 (5) khi không dấu, nhánh này sẽ được thực hiện
addi t3, t3, 1            # Dòng này sẽ bị bỏ qua

bgeu_taken2:
addi t4, t4, 1            # t4 = 12 (đếm tất cả các nhánh thành công)




# machine code
# 00A00293
# 00500313
# FF800393
# 00000E13
# 00000E93
# 00528463
# 001E0E13
# 001E8E93
# 00628463
# 001E0E13
# 001E8E93
# 00629463
# 001E0E13
# 001E8E93
# 00529463
# 001E0E13
# 001E8E93
# 00534463
# 001E0E13
# 001E8E93
# 0062C463
# 001E0E13
# 001E8E93
# 0062D463
# 001E0E13
# 001E8E93
# 00535463
# 001E0E13
# 001E8E93
# 00536463
# 001E0E13
# 001E8E93
# 0063E463
# 001E0E13
# 001E8E93
# 0062F463
# 001E0E13
# 001E8E93
# 0063F463
# 001E0E13
# 001E8E93
# 064E0E13
# FFDFF06F
