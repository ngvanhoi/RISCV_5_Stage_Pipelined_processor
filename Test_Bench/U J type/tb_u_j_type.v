`timescale 1ns/1ps

module tb_u_j_type;

    // Tín hiệu đồng hồ và reset
    reg clk;
    reg rst_n;

    // Tín hiệu đầu ra từ DUT (mô-đun 'top' của bạn)
    wire [31:0] WriteDataM;
    wire [31:0] ALUResultM;
    wire MemWriteM;

    // Kết nối với DUT
    top DUT (
        .clk(clk),
        .rst_n(rst_n),
        .WriteDataM(WriteDataM),
        .ALUResultM(ALUResultM),
        .MemWriteM(MemWriteM)
    );

    // Xử lý đồng hồ
    initial begin
        clk = 0;
        forever #5 clk = ~clk; // Chu kỳ 10ns
    end

    // Các biến cho quá trình kiểm tra
    integer expected_file;
    integer success_count;
    integer total_tests;
    reg [31:0] expected_value;

    initial begin
        // Mở file kết quả mong muốn
        expected_file = $fopen("C:\\Users\\ADMIN\\Downloads\\RISC-V-32I-5-stage-Pipeline-Processor\\RISC-V-32I-5-stage-Pipeline-Processor\\Test_Bench\\U J type\\U_J_expected_output.txt", "r");
        if (!expected_file) begin
            $error("Lỗi: Không thể mở file expected_output.txt!");
            $finish;
        end

        // Khởi tạo các biến
        success_count = 0;
        total_tests = 0;

        // Reset bộ xử lý
        rst_n = 0;
        #10 rst_n = 1;

        // Bắt đầu chu trình kiểm tra
        // Đợi một số chu kỳ để pipeline được điền đầy
        repeat (3) @(posedge clk);
        
        forever @(posedge clk) begin
            // Kiểm tra xem đã đọc hết file chưa
            if ($feof(expected_file)) begin
                $display("-----------------------------------");
                $display("Total tests: %0d", total_tests);
                $display("Successful tests: %0d", success_count);
                if (success_count == total_tests) begin
                    $display("SUCCEED!");
                end else begin
                    $display("FAILED!");
                end
                $fclose(expected_file);
                $finish;
            end
            
            // Đọc giá trị mong muốn từ file
            if ($fscanf(expected_file, "%h", expected_value) == 1) begin
                total_tests = total_tests + 1;

                // So sánh giá trị thực tế (ALUResultM) với giá trị mong muốn
                if (ALUResultM === expected_value) begin
                    $display("Test instr %0d SUCCEED: expect value %h, actual value %h", total_tests, expected_value, ALUResultM);
                    success_count = success_count + 1;
                end else begin
                    $error("Test instr %0d FAILED: expect value %h, actual value %h", total_tests, expected_value, ALUResultM);
                    $fclose(expected_file);
                    $finish;
                end
            end else begin
                // Nếu đọc file lỗi
                $error("Error reading from expected_output.txt");
                $finish;
            end
        end
    end
endmodule
