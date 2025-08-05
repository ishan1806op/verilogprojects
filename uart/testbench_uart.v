module uart_test (
    input wire clk,
    input wire reset,
    input wire rx,
    input wire [2:0] btn,
    output wire tx,
    output wire [3:0] an,
    output wire [7:0] sseg,
    output wire [7:0] led
);

    wire tx_full, rx_empty, btn_tick;
    wire [7:0] rec_data, rec_data1;

    uart uart_unit (
        .clk(clk),
        .reset(reset),
        .rd_uart(btn_tick),
        .wr_uart(btn_tick),
        .rx(rx),
        .w_data(rec_data1),
        .tx_full(tx_full),
        .rx_empty(rx_empty),
        .r_data(rec_data),
        .tx(tx)
    );

    debounce btn_db_unit (
        .clk(clk),
        .reset(reset),
        .sw(btn[0]),
        .db_level(),
        .db_tick(btn_tick)
    );

    assign rec_data1 = rec_data + 1;
    assign led = rec_data;
    assign an = 4'b1110;
    assign sseg = {1'b1, ~tx_full, 2'b11, ~rx_empty, 3'b111};

endmodule
module debounce #(
    parameter DELAY_CYCLES = 500_000
) (
    input wire clk,
    input wire reset,
    input wire sw,
    output reg db_level,
    output wire db_tick
);

    localparam [1:0] IDLE = 2'b00;
    localparam [1:0] WAIT_STABLE = 2'b01;
    localparam [1:0] PRESSED = 2'b10;

    reg [1:0] state, next_state;
    reg [$clog2(DELAY_CYCLES)-1:0] counter;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            state <= IDLE;
            counter <= 0;
            db_level <= 1'b1;
        end else begin
            state <= next_state;
            if (next_state != state) begin
                counter <= 0;
            end else begin
                counter <= counter + 1;
            end
        end
    end

    always @* begin
        next_state = state;
        case (state)
            IDLE:
                if (sw == 0) begin
                    next_state = WAIT_STABLE;
                end
            WAIT_STABLE:
                if (sw == 1) begin
                    next_state = IDLE;
                end else if (counter == DELAY_CYCLES) begin
                    next_state = PRESSED;
                    db_level = 1'b0;
                end
            PRESSED:
                if (sw == 1) begin
                    next_state = IDLE;
                    db_level = 1'b1;
                end
            default:
                next_state = IDLE;
        endcase
    end

    assign db_tick = (state == WAIT_STABLE) && (next_state == PRESSED);

endmodule
