
// Inputs and outputs: 
// clk
// image index
// start flag

// Outputs
// classification result
// DONE flag


// States
// IDLE
// START
// CLASSIFY the input image
// DONE

// Within classify, we need to:
        // Iterate over 0-9
            // Interate over pixels and corresponding weights and sum product
        // Iterate over biases
            // add bias to score
        // Iterate over score and find best

    // Loads all take a cycle

    // 3 steps, weight, bias, score

    // scores will be a 10-element array with scores (signed 32-bit to be safe)

    // WEIGHT
        // current_digit will indicate digits for the weight step

        // weight_data_loaded will indicate whether the pixel and weight 
        // have been loaded for this index

        // alternate between loading, and then calulating and accumulating

    // BIAS
        // current_digit will indicate digit
        // bias_data_loaded will indicate whether the bias data is loaded

        // alternate between loading, and then calculating and accumulating

    // SCORE
        // current_digit will indicate digit



module classifier(
    input logic clk,
    input logic [3:0] brightness,
    input logic start,
    output logic [3:0] classification_result,
    output logic done,
    output logic [5:0] pixel_idx
);

    // State encoding
    typedef enum logic [1:0] {
        IDLE,
        START,
        CLASSIFY,
        DONE
    } state_t;

    state_t current_state = IDLE;

    
    typedef enum logic [1:0] {
        WEIGHT,
        BIAS,
        SCORE
    } classify_state_t;

    classify_state_t classify_state = WEIGHT;

    logic signed [31:0] scores [0:9];

    logic [$clog2(10)-1:0] current_digit;

    logic weight_data_loaded;

    logic signed [7:0] weight;
    logic [5:0] pixel;

    logic bias_data_loaded;

    logic signed [15:0] bias;


    logic [$clog2(10)-1:0] score_idx;


    // Output logic
    always_comb begin
        done = (current_state == DONE);
    end

    // Drive pixel index
    assign pixel_idx = pixel;

    // Memory reading

    // Weights
    rom #(
        .INIT_FILE      ("mem/weights.hex"),
        .DEPTH          (640),
        .DATA_WIDTH     (8)
    ) weight_rom (
        .clk            (clk),
        .read_address   (10'(current_digit) * 10'd64 + 10'(pixel)),
        .read_data      (weight) // implicit signed conversion, it will still work
    );

    /*
    // Pixels
    rom #(
        .INIT_FILE      ("mem/images.hex"),
        .DEPTH          (1280),
        .DATA_WIDTH     (4)
    ) image_rom (
        .clk            (clk),
        .read_address   (11'(image_idx) * 11'd64 + 11'(pixel)),
        .read_data      (brightness) 
    );
    */


    // Biases
    rom #(
        .INIT_FILE      ("mem/bias.hex"),
        .DEPTH          (10),
        .DATA_WIDTH     (16)
    ) bias_rom (
        .clk            (clk),
        .read_address   (current_digit),
        .read_data      (bias)
    );


    always_ff @(posedge clk) begin

        // State machine
        case (current_state)
            IDLE: begin
                if (start) begin
                    current_state <= START;
                end else begin
                    current_state <= IDLE;
                end
            end

            START: begin
                // reset everything
                current_digit <= 0;
                weight_data_loaded <= 0;
                bias_data_loaded <= 0;
                pixel <= 0;
                classify_state <= WEIGHT;
                classify_state <= WEIGHT;
                classification_result <= 0;
                score_idx <= 0;

                for (int i = 0; i < 10; i++) begin
                    scores[i] <= 0;
                end

                current_state <= CLASSIFY;
            end

            CLASSIFY: begin
                case (classify_state)
                    WEIGHT: begin
                        classify_state <= WEIGHT;

                        if (weight_data_loaded) begin
                            // ok because the smaller one will be extended and math will work
                            scores[current_digit] <= scores[current_digit] + (weight * $signed({4'b0, brightness}));
                            weight_data_loaded <= 0;
                           
                            pixel <= pixel + 1;
                            if (pixel == 63) begin
                                pixel <= 0;
                                current_digit  <= current_digit + 1;
                                if (current_digit == 9) begin
                                    classify_state <= BIAS;
                                    current_digit <= 0;
                                end
                            end

                        end else begin
                            // the weight and pixel data is loading, do nothing
                            weight_data_loaded <= 1;
                        end
                    end

                    BIAS: begin
                        classify_state <= BIAS;
                        if (bias_data_loaded) begin
                            // ok because the smaller one will be extended and math will work
                            scores[current_digit] <= scores[current_digit] + bias;
                            bias_data_loaded <= 0;

                            current_digit <= current_digit + 1;
                            if (current_digit == 9) begin
                                current_digit <= 0;
                                classify_state <= SCORE;
                            end
                        end else begin
                            // the bias data is loading, do nothing
                            bias_data_loaded <= 1;
                        end
                    end

                    SCORE: begin

                        if (scores[score_idx] > scores[classification_result]) begin
                            classification_result <= score_idx;
                        end

                        if (score_idx == 9) begin
                            current_state <= DONE;
                        end else begin
                            score_idx <= score_idx + 1;
                        end
                    end
                endcase
            end

            DONE: begin
                current_state <= IDLE;
                // the done output will be true for one tick
            end
        endcase
    end

endmodule












