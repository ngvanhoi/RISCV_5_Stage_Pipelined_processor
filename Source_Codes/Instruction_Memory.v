module Instruction_Memory (
    input      [31:0] A,
    output     [31:0] instr
);
    reg [31:0] instructions_Value [255:0];  //maximum 256 instruction 

    initial begin
        $readmemh("C:\\Users\\ADMIN\\Downloads\\RISC-V-32I-5-stage-Pipeline-Processor\\RISC-V-32I-5-stage-Pipeline-Processor\\instruction.txt", instructions_Value);
    end

    assign instr = instructions_Value[A[31:2]];

    
endmodule