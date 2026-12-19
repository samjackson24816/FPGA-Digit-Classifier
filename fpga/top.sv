`include "rom.sv"
`include "ws2812b.sv"
`include "uart_rx.sv"
`include "controller.sv"
`include "classifier.sv"


// led_matrix top level module

module top(
    input logic     clk,
    input logic     SW,
    input logic     BOOT,
    input logic     RX,
    output logic    _48b,
    output logic    _45a
);
    logic [5:0] pixel; // which pixel we are drawing, 0-63
    logic [3:0] image_brightness; // The brightness level of this pixel on the input image
    logic glyph_brightness; // The brightness level of this pixel on the glyph

    logic [23:0] shift_reg = 24'd0;
    logic [7:0] led_brightness; // the brightness of the led

    logic load_sreg;
    logic transmit_pixel;
    logic shift;
    logic ws2812b_out;


    logic [$clog2(20)-1:0] image_idx = 0; // The drawn image, 0-19 

    logic [$clog2(10)-1:0] classifier_output; 
    logic [$clog2(10)-1:0] guessed_digit;

    typedef enum logic {
        SHOW_INPUT,
        SHOW_OUTPUT
    } display_mode_t;


    display_mode_t display_mode = SHOW_INPUT; // show input or show output


    logic classifier_start = 1; // Drive high when the classifier should start
    logic classifier_done; // flag goes high for one cycle when classifier is done


    classifier classer (
        .clk                    (clk),
        .image_idx              (image_idx),
        .classification_result  (classifier_output),
        .start                  (classifier_start),
        .done                   (classifier_done)
    );

    always_ff @(posedge clk) begin
        if (classifier_done) begin
            guessed_digit <= classifier_output;
        end
    end

    /*
    Image format:
    Pixel values range 0-15, so a full byte will always have empty space in its first four bits
    This means we can use an 0xFF byte as a marker, because it will never be sent as a pixel value

    We signal a new image by sending 0xFF byte.  Then we send the pixels, one at a time 
        until all 64 pixels are sent over
    */


    logic [5:0] live_pixel_idx = 0;
    logic [3:0] live_image [0:63];
    logic [3:0] image [0:63];


    logic [7:0] live_byte;

    logic byte_valid;

    typedef enum logic {
        READING,
        IDLE
    } image_reader_state_t;

    image_reader_state_t image_reader_state = IDLE;


    uart_rx reciever (
        .clk            (clk),
        .rx             (RX),
        .data           (live_byte),
        .valid          (byte_valid) // goes high once when a new byte has been loaded
    );

    always_ff @(posedge clk) begin

        // load the image whenever we are idling
        if (image_reader_state == IDLE) begin
            image <= live_image;
        end

        if (byte_valid) begin

            case (image_reader_state) 

                IDLE: begin
                    // Waiting for high bit
                    if (live_byte == 8'hFF) begin
                        image_reader_state <= READING;
                    end
                end
                
                READING: begin
                    live_image[live_pixel_idx] <= live_byte[3:0];

                    if (live_pixel_idx == 6'd63) begin
                        // got to the end of the image, load it
                        image_reader_state <= IDLE;
                        live_pixel_idx <= 0;
                    end else begin
                        live_pixel_idx <= live_pixel_idx + 1;
                    end
                end
                
            endcase
            
        end
    end

    assign image_brightness = image[pixel];



    /*
    rom #(
        .INIT_FILE      ("mem/images.hex"),
        .DEPTH          (1280),
        .DATA_WIDTH     (4)
    ) image_reader (
        .clk            (clk),
        .read_address   ((11'(image_idx) * 11'd64) + 11'(pixel)),
        .read_data      (image_brightness)
    );
    */


    rom #(
        .INIT_FILE      ("mem/glyphs.hex"),
        .DEPTH          (640),
        .DATA_WIDTH     (1)
    ) glyph_reader (
        .clk            (clk),
        .read_address   ((10'(guessed_digit) * 10'd64) + 10'(pixel)),
        .read_data      (glyph_brightness)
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


    /*
    // Button press logic

    localparam [16:0] BUTTON_CHECK_CYCLES = 17'd120000; // 10 ms at 12 MHz, slower than button bouncing

    logic [16:0] button_timer = 0;

    logic sw_last = 1; // SW at the previous check (1 = not pressed)

    always_ff @(posedge clk) begin
        classifier_start <= 0; // Reset the classifier start signal each cycle

        if (button_timer == BUTTON_CHECK_CYCLES - 1) begin
            button_timer <= 0;
            sw_last <= SW;
            if (sw_last && !SW) begin // was up, now down: a new press

                // Logic to do when the button is pressed

                // Increment the image index, wrapping around after 19

                case (display_mode)

                    SHOW_INPUT: begin
                        display_mode <= SHOW_OUTPUT;
                        // Show output setup
                    end

                    SHOW_OUTPUT: begin
                        // Show input setup
                        display_mode <= SHOW_INPUT;

                        // Drive classifier high (for now its always high)
                        classifier_start <= 1;            

                        image_idx <= (image_idx == 19) ? 5'd0 : image_idx + 1;
                    end

                endcase

            end
        end
        else begin
            button_timer <= button_timer + 1;
        end
    end
    */

    // LED brightness adjustment
    always_comb begin

        case (display_mode)
            SHOW_INPUT: begin
                // Squared to make lower values dimmer, which makes the hand-drawn images look better
                led_brightness = image_brightness * image_brightness;
            end

            SHOW_OUTPUT: begin
                // Either half brightness or zero
                if (glyph_brightness) begin
                    led_brightness = 8'd128;
                end else begin
                    led_brightness = 8'd0;
                end
            end
            
            
        endcase
    
    end


    always_ff @(posedge clk) begin
        if (load_sreg) begin
                // WS2812B order is green, red, blue, show green only
                // make it less bright for now
                shift_reg <= { 2'd0, led_brightness[7:2], 8'd0, 8'd0}; 
        end
        else if (shift) begin
            shift_reg <= { shift_reg[22:0], 1'b0 };
        end
    end

    assign _48b = ws2812b_out;
    assign _45a = ~ws2812b_out;

endmodule
