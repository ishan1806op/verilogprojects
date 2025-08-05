module uart
#(
    parameter DBIT = 8,
    parameter SB_TICK = 16,
    parameter DVSR = 163,
    parameter DVSR_BIT = 8,
    parameter FIFO_W = 2
)
(
    input wire clk, reset,
    input wire rd_uart, wr_uart, rx,
    input wire [7:0] w_data,
    output wire tx_full, rx_empty, tx,
    output wire [7:0] r_data
);

    wire tick, rx_done_tick, tx_done_tick;
    wire tx_empty, tx_fifo_not_empty;
    wire [7:0] tx_fifo_out, rx_data_out;

    mod_m_counter #(.M(DVSR), .N(DVSR_BIT)) baud_gen_unit
        (.clk(clk), .reset(reset), .q(), .max_tick(tick));

    uart_rx #(.DBIT(DBIT), .SB_TICK(SB_TICK)) uart_rx_unit
        (.clk(clk), .reset(reset), .rx(rx), .s_tick(tick),
         .rx_done_tick(rx_done_tick), .dout(rx_data_out));

    fifo #(.B(DBIT), .W(FIFO_W)) fifo_rx_unit
        (.clk(clk), .reset(reset), .rd(rd_uart), .wr(rx_done_tick),
         .w_data(rx_data_out), .empty(rx_empty), .full(), .r_data(r_data));

    fifo #(.B(DBIT), .W(FIFO_W)) fifo_tx_unit
        (.clk(clk), .reset(reset), .rd(tx_done_tick), .wr(wr_uart),
         .w_data(w_data), .empty(tx_empty), .full(tx_full), .r_data(tx_fifo_out));

    uart_tx #(.DBIT(DBIT), .SB_TICK(SB_TICK)) uart_tx_unit
        (.clk(clk), .reset(reset), .start(tx_fifo_not_empty), .s_tick(tick),
         .din(tx_fifo_out), .tx_done_tick(tx_done_tick), .tx(tx));

    assign tx_fifo_not_empty = ~tx_empty;

endmodule
module mod_m_counter
#(
    parameter M = 163,
    parameter N = 8
)
(
    input wire clk, reset,
    output wire max_tick,
    output wire [N-1:0] q
);

    reg [N-1:0] r_reg;
    wire [N-1:0] r_next;

    always @(posedge clk or posedge reset)
    begin
        if (reset)
            r_reg <= 0;
        else
            r_reg <= r_next;
    end

    assign r_next = (r_reg == M-1) ? 0 : r_reg + 1;
    assign max_tick = (r_reg == M-1);
    assign q = r_reg;

endmodule
module fifo
#(
    parameter B = 8,
    parameter W = 2
)
(
    input wire clk, reset,
    input wire rd, wr,
    input wire [B-1:0] w_data,
    output wire empty, full,
    output wire [B-1:0] r_data
);

    localparam DEPTH = 1 << W;
    reg [B-1:0] mem [DEPTH-1:0];
    reg [W-1:0] wr_ptr, rd_ptr;
    reg [W:0] num_elements;

    always @(posedge clk or posedge reset)
    begin
        if (reset)
        begin
            wr_ptr <= 0;
            rd_ptr <= 0;
            num_elements <= 0;
        end
        else
        begin
            if (wr && !full)
            begin
                mem[wr_ptr] <= w_data;
                wr_ptr <= wr_ptr + 1;
            end
            if (rd && !empty)
            begin
                rd_ptr <= rd_ptr + 1;
            end
            if (wr && !full && !(rd && !empty))
                num_elements <= num_elements + 1;
            else if (!wr && (rd && !empty))
                num_elements <= num_elements - 1;
        end
    end

    assign full = (num_elements == DEPTH);
    assign empty = (num_elements == 0);
    assign r_data = mem[rd_ptr];

endmodule
module uart_rx
#(
    parameter DBIT = 8,
    parameter SB_TICK = 16
)
(
    input wire clk, reset,
    input wire rx,
    input wire s_tick,
    output reg rx_done_tick,
    output reg [DBIT-1:0] dout
);

    localparam [1:0] IDLE = 2'b00, START = 2'b01, DATA = 2'b10, STOP = 2'b11;
    reg [1:0] state, next_state;
    reg [3:0] s_reg, n_reg;
    reg [2:0] b_reg, b_next;

    always @(posedge clk or posedge reset)
    begin
        if (reset)
        begin
            state <= IDLE;
            s_reg <= 0;
            b_reg <= 0;
        end
        else
        begin
            state <= next_state;
            s_reg <= n_reg;
            b_reg <= b_next;
        end
    end

    always @*
    begin
        next_state = state;
        rx_done_tick = 0;
        n_reg = s_reg;
        b_next = b_reg;
        
        case (state)
            IDLE:
                if (~rx)
                begin
                    next_state = START;
                    n_reg = 0;
                end
            START:
                if (s_tick)
                begin
                    if (s_reg == 7)
                    begin
                        next_state = DATA;
                        n_reg = 0;
                        b_next = 0;
                    end
                    else
                        n_reg = s_reg + 1;
                end
            DATA:
                if (s_tick)
                begin
                    if (s_reg == 15)
                    begin
                        n_reg = 0;
                        dout[b_reg] = rx;
                        if (b_reg == DBIT-1)
                            next_state = STOP;
                        else
                            b_next = b_reg + 1;
                    end
                    else
                        n_reg = s_reg + 1;
                end
            STOP:
                if (s_tick)
                begin
                    if (s_reg == SB_TICK-1)
                    begin
                        next_state = IDLE;
                        rx_done_tick = 1;
                    end
                    else
                        n_reg = s_reg + 1;
                end
        endcase
    end
endmodule
module uart_tx
#(
    parameter DBIT = 8,
    parameter SB_TICK = 16
)
(
    input wire clk, reset,
    input wire start,
    input wire s_tick,
    input wire [DBIT-1:0] din,
    output reg tx_done_tick,
    output reg tx
);

    localparam [1:0] IDLE = 2'b00, START = 2'b01, DATA = 2'b10, STOP = 2'b11;
    reg [1:0] state, next_state;
    reg [3:0] s_reg, n_reg;
    reg [2:0] b_reg, b_next;
    reg [DBIT-1:0] d_reg, d_next;

    always @(posedge clk or posedge reset)
    begin
        if (reset)
        begin
            state <= IDLE;
            s_reg <= 0;
            b_reg <= 0;
            d_reg <= 0;
            tx <= 1;
        end
        else
        begin
            state <= next_state;
            s_reg <= n_reg;
            b_reg <= b_next;
            d_reg <= d_next;
        end
    end

    always @*
    begin
        next_state = state;
        tx_done_tick = 0;
        n_reg = s_reg;
        b_next = b_reg;
        d_next = d_reg;
        tx = 1'b1;

        case(state)
            IDLE:
                begin
                    tx = 1;
                    if (start)
                    begin
                        next_state = START;
                        d_next = din;
                        n_reg = 0;
                    end
                end
            START:
                begin
                    tx = 0;
                    if (s_tick)
                    begin
                        if (s_reg == 15)
                        begin
                            next_state = DATA;
                            n_reg = 0;
                            b_next = 0;
                        end
                        else
                            n_reg = s_reg + 1;
                    end
                end
            DATA:
                begin
                    tx = d_reg[b_reg];
                    if (s_tick)
                    begin
                        if (s_reg == 15)
                        begin
                            n_reg = 0;
                            if (b_reg == DBIT-1)
                                next_state = STOP;
                            else
                                b_next = b_reg + 1;
                        end
                        else
                            n_reg = s_reg + 1;
                    end
                end
            STOP:
                begin
                    tx = 1;
                    if (s_tick)
                    begin
                        if (s_reg == SB_TICK-1)
                        begin
                            next_state = IDLE;
                            tx_done_tick = 1;
                        end
                        else
                            n_reg = s_reg + 1;
                    end
                end
        endcase
    end
endmodule
