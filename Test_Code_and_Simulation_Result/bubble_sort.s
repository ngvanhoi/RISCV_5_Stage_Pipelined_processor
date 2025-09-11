addi t0, zero, 0x100
addi t1, zero, 5
sw t1, 0(t0)
addi t1, zero, 2
sw t1, 4(t0)
addi t1, zero, 8
sw t1, 8(t0)
addi t1, zero, 1
sw t1, 12(t0)
addi t1, zero, 9
sw t1, 16(t0)

addi s0, zero, 0x100
addi s1, zero, 5
add s2, zero, zero
outer_loop:
    addi t0, s1, -1
    bge s2, t0, end_sort
    add s3, zero, zero
inner_loop:
    sub t0, s1, s2
    addi t0, t0, -1
    bge s3, t0, end_inner
    slli t1, s3, 2
    add t1, s0, t1
    lw t2, 0(t1)
    lw t3, 4(t1)
    ble t2, t3, no_swap
    sw t3, 0(t1)
    sw t2, 4(t1)
no_swap:
    addi s3, s3, 1
    j inner_loop
    end_inner:
    addi s2, s2, 1
    j outer_loop
end_sort:
addi s5, zero, 0x200  # s5 = con trỏ đến vùng nhớ kết quả

# Đọc từng giá trị đã sắp xếp từ 0x100 và ghi ra 0x200
lw t0, 0(s0)
sw t0, 0(s5)
lw t1, 4(s0)
sw t1, 4(s5)
lw t2, 8(s0)
sw t2, 8(s5)
lw t3, 12(s0)
sw t3, 12(s5)
lw t4, 16(s0)
sw t4, 16(s5)

# Phần 4 (MỚI): Báo hiệu hoàn thành cho Testbench
addi t0, zero, 1       # Giá trị báo hiệu thành công
addi s5, zero, 0x300   # Địa chỉ báo hiệu
sw t0, 0(s5)

# Phần 5 (MỚI): Vòng lặp vô hạn để dừng chương trình
done:
    j done


