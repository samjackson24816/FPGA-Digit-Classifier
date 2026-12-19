
// Reference: https://nandland.com/uart-serial-port-module/


/*

Our UART Behavior

The rx line is our data line
When it drops to zero, a new byte is coming in
We should read on what we presume is the middle of the bits for best accuracy
After we get a zero to start, we skip that and then read in the next 8 bits at the baud rate
Then, in the middle of the stop bit which is 1, we make sure its 1 and set our valid flag to true if it is

The CP2102 adapter sends at 115200 baud, with no parity bit and one stop bit

1 bit = 1/115200 s = 8.680556 microseconds = 104 clock cycles at 12 MHz
least significant bit first

States:

IDLE: waiting for the line to go to zero

START: line goes to zero, wait half a period to get to the middle
    If its still zero, its real and we should read, if not go back to idle

READ: wait a full period, then shift in the value on the line, do that 8 times

STOP: wait a full period, then check if the value is 1, if its not the line is messed up
    and if it is the byte is valid and we can send it out


*/


module uart_rx (
    input  logic       clk,
    input  logic       rx,      // idles high
    output logic [7:0] data,    // the byte, held at least while valid is high
    output logic       valid    // high for exactly one cycle per byte
);

parameter CLKS_PER_BIT = 104;

typedef enum logic [1:0] {
    IDLE,
    START,
    READ,
    STOP
} uart_state_t;

uart_state_t uart_state = IDLE;

logic rx_val;


logic [7:0] received = 8'd0;


// because rx changes based on the senders clock, it could change between multiple things reading it
// we cache its result in a variable so we all read from a stable clock-synced source
always_ff @(posedge clk) begin
    rx_val <= rx;
end


// counts clock cycles within one bit, so it only needs to reach CLKS_PER_BIT (7 bits for 104)
logic [$clog2(CLKS_PER_BIT)-1:0] counter = 0;
logic [$clog2(CLKS_PER_BIT)-1:0] target = 0;

logic [2:0] bits_idx = 0; // 0-7 counter for bits during reading


always_ff @(posedge clk) begin
    counter <= counter + 1;
    valid <= 0;

    case (uart_state) 
        IDLE:
            if (rx_val == 0) begin
                uart_state <= START;
                target <= CLKS_PER_BIT / 2;
                counter <= 0;
            end
        START:
            if (counter == target-1) begin
                // Check again whether it's really a start bit
                if (rx_val == 0) begin
                    uart_state <= READ;
                    // Jump to middle of first bit input
                    bits_idx <= 0;
                    target <= CLKS_PER_BIT;
                    counter <= 0;
                end else begin
                    uart_state <= IDLE;
                end
            end
        READ:
            if (counter == target-1) begin
                counter <= 0;
                target <= CLKS_PER_BIT;

                // Shift the value into the highest bit of the received value (come in low to high)
                received <= {rx_val, received[7:1]};

                bits_idx <= bits_idx + 1; // 3 bits, so it wraps from 7 back to 0
                if (bits_idx == 7) begin
                    // last bit, continue to stop
                    uart_state <= STOP;
                end
                
            end
        STOP:
            if (counter == target-1) begin
                if (rx_val == 1) begin
                    // valid byte, send it along
                    data <= received;
                    valid <= 1;
                end
                uart_state <= IDLE;
            end
    endcase
end

endmodule


