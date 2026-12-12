`include "rom.sv"
`include "ws2812b.sv"
`include "controller.sv"

// led_matrix top level module

module top(
    input logic     clk,
    input logic     SW,
    input logic     BOOT,
    output logic    _48b,
    output logic    _45a
);

    logic [$clog2(20)-1:0] image_idx = 0; // The drawn image, 0-19 

    logic [5:0] pixel; // which pixel we are drawing, 0-63

    logic [3:0] brightness; // The brightness level, 0-15

    logic [23:0] shift_reg = 24'd0;
    logic [7:0] led_brightness;
    logic load_sreg;
    logic transmit_pixel;
    logic shift;
    logic ws2812b_out;


    rom #(
        .INIT_FILE      ("mem/images.hex"),
        .DEPTH          (1280),
        .DATA_WIDTH     (4)
    ) u1 (
        .clk            (clk),
        .read_address   ((11'(image_idx) * 11'd64) + 11'(pixel)),
        .read_data      (brightness)
    );

    // Instance the WS2812B output driver
    ws2812b u4 (
        .clk            (clk),
        .serial_in      (shift_reg[23]),
        .transmit       (transmit_pixel),
        .ws2812b_out    (ws2812b_out),
        .shift          (shift)
    );

    // Instance the controller
    controller u5 (
        .clk            (clk),
        .load_sreg      (load_sreg),
        .transmit_pixel (transmit_pixel),
        .pixel          (pixel)
    );


    // Button press logic

    localparam [16:0] BUTTON_CHECK_CYCLES = 17'd120000; // 10 ms at 12 MHz, slower than button bouncing

    logic [16:0] button_timer = 0;

    logic sw_last = 1; // SW at the previous check (1 = not pressed)

    always_ff @(posedge clk) begin
        if (button_timer == BUTTON_CHECK_CYCLES - 1) begin
            button_timer <= 0;
            sw_last <= SW;
            if (sw_last && !SW) begin // was up, now down: a new press

                // Logic to do when the button is pressed

                // Increment the image index, wrapping around after 19
                image_idx <= (image_idx == 19) ? 5'd0 : image_idx + 1;
            end
        end
        else begin
            button_timer <= button_timer + 1;
        end
    end

    // LED brightness adjustment
    always_comb begin

        // Cubed to make lower values dimmer, which makes the hand-drawn images look better
        led_brightness = brightness * brightness;
    end


    always_ff @(posedge clk) begin
        if (load_sreg) begin
                // WS2812B order is green, red, blue, show green only
                shift_reg <= { led_brightness, 8'd0, 8'd0}; 
        end
        else if (shift) begin
            shift_reg <= { shift_reg[22:0], 1'b0 };
        end
    end

    assign _48b = ws2812b_out;
    assign _45a = ~ws2812b_out;

endmodule
