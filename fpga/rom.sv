
module rom #(
    parameter INIT_FILE = "",
    parameter DEPTH = 2048,
    parameter DATA_WIDTH = 8
)(
    input logic clk,
    input logic [$clog2(DEPTH)-1:0] read_address,
    output logic [DATA_WIDTH-1:0] read_data
);

    logic [DATA_WIDTH-1:0] mem [0:DEPTH-1];

    initial if (INIT_FILE) begin
        $readmemh(INIT_FILE, mem);
    end

    always_ff @(posedge clk) begin
        read_data <= mem[read_address];
    end

endmodule