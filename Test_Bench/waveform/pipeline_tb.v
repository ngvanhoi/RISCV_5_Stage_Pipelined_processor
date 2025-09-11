`timescale 1ns / 1ps

module Pipeline_TB();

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

    reg [31:0] register_file [31:0];

    // Xử lý đồng hồ
    initial begin
        clk = 0;
        forever #5 clk = ~clk; // Chu kỳ 10ns
    end

    // Các biến cho quá trình kiểm tra
        integer expected_file;
        integer expected_a3; 

    initial begin
        // Mở file kết quả mong muốn
        expected_file = $fopen("C:\\Users\\ADMIN\\Downloads\\RISC-V-32I-5-stage-Pipeline-Processor\\RISC-V-32I-5-stage-Pipeline-Processor\\Test_Bench\\waveform\\expect_output.txt", "r");
        if (!expected_file) begin
            $error("Lỗi: Không thể mở file expected_output.txt!");
            $finish;
        end

        // Reset bộ xử lý
        rst_n = 0;
        #10 rst_n = 1;

        // Bắt đầu chu trình kiểm tra
        repeat (100) @(posedge clk);

        // Đọc giá trị mong muốn từ file
        if ($fscanf(expected_file, "%h", expected_a3) == 1) begin

            // So sánh giá trị thực tế (ALUResultM) với giá trị mong muốn
            if (DUT.core_top.datapath_i.RF.Registers[13] === expected_a3) begin
                $display("SUCCEEDED: expect value %h, actual value %h", expected_a3, DUT.core_top.datapath_i.RF.Registers[13]);
                $finish;
            end else begin
                $error("FAILED: expect value %h, actual value %h", expected_a3, DUT.core_top.datapath_i.RF.Registers[13]);
                $fclose(expected_file);
                $finish;
            end
        end else begin
            // Nếu đọc file lỗi
            $error("Error reading from expected_output.txt");
            $finish;
        end
    
    end

endmodule