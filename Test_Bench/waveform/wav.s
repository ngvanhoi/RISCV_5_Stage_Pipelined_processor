_start:
    addi x1, x0, 10        # x1 = 10
    addi x2, x0, 5         # x2 = 5
    addi x3, x0, 20        # x3 = 20
    addi x4, x0, 3         # x4 = 3
    add  x5, x2, x3        # x5 = x2 + x3
    add  x6, x5, x4        # x6 = x5 + x4
    addi x10, x0, 40       # x10 = 40
    lui  x14, 0x1          # x14 = 0x1000
    addi x14, x14, 1582    # x14 = x14 + 1582
    sw   x14, 0(x10)       # store x14 vào địa chỉ [x10]
    lw   x11, 0(x10)       # load lại vào x11
    add  x12, x11, x0      # x12 = x11
    beq  x11, x10, branch_taken
    addi x13, x0, 111      # nếu không nhảy thì x13 = 111
    jal  x1, branch_end    # jump tới branch_end

branch_taken:
    addi x13, x0, 222      # nếu nhảy thì x13 = 222

branch_end:
    addi x0, x0, 0         # kết thúc (nop)


# 00A00093
# 00500113
# 01400193
# 00300213
# 003102B3
# 00428333
# 02800513
# 00001737
# 62E70713
# 00E52023
# 00052583
# 00058633
# 00A58663
# 06F00693
# 008000EF
# 0DE00693
# 00000013


