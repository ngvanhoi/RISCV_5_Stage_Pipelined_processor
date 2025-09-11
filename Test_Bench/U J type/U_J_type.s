# RISC-V U and J Type Instructions Test
    lui sp, 0x10000 # Point sp to 0x80000000
    lui t0, 0x12345 # t0 = 0x12345000
    lui t1, 0xABCDE # t1 = 0xABCDE000
    auipc t2, 0x20000  # t2 = pc + 0x20000000
    jal t3, store_results
    addi t0, t0, 1

store_results:
    sw t0, 0(sp)   # Store 0x12345001
    sw t1, 4(sp)   # Store 0xABCDE000
    sw t2, 8(sp)   # Store pc + 0x20000000
    sw t3, 12(sp)  # Store return address from JAL

# End of program
    nop

