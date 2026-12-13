`default_nettype none
module recovery (
    input wire clk,
    input wire rst,
    input wire complete,
    input wire [2:0] fault,
    input wire launched,
    input wire clear_stats,
    output wire cooling,
    output wire probation,
    output wire trip,
    output reg [7:0] remaining,
    output reg [2:0] level,
    output reg [7:0] streak,
    output reg [2:0] last_fault,
    output reg [7:0] recoveries,
    output reg [7:0] outages
);

localparam NORMAL = 2'd0;
localparam QUIET = 2'd1;
localparam TEST = 2'd2;
localparam WAIT_RESULT = 2'd3;
reg [1:0] state;
reg [7:0] delay_count;

wire failed = complete && fault != 0;
wire success = complete && fault == 0;
assign trip = failed && (state == WAIT_RESULT || streak != 0);
assign cooling = state == QUIET;
assign probation = state == TEST || state == WAIT_RESULT;

// After two consecutive transport failures the probe rests for eight
// clocks. Further failed trials double the rest up to 128 clocks.
// A wide or sparse surface measurement still proves the link works.
always @* begin
    case (level)
        0: delay_count = 8'd8;
        1: delay_count = 8'd16;
        2: delay_count = 8'd32;
        3: delay_count = 8'd64;
        default: delay_count = 8'd128;
    endcase
end

always @(posedge clk) begin
    if (rst) begin
        state <= NORMAL;
        remaining <= 0;
        streak <= 0;
        last_fault <= 0;
        level <= 0;
    end else begin
        if (failed) begin
            last_fault <= fault;
            if (streak != 255)
                streak <= streak + 1'b1;
        end else if (success) begin
            streak <= 0;
        end
        case (state)
            NORMAL: begin
                if (trip) begin
                    state <= QUIET;
                    remaining <= delay_count;
                    level <= 1;
                end
            end
            QUIET: begin
                if (remaining == 1) begin
                    state <= TEST;
                    remaining <= 0;
                end else begin
                    remaining <= remaining - 1'b1;
                end
            end
            TEST: begin
                if (launched)
                    state <= WAIT_RESULT;
            end
            WAIT_RESULT: begin
                if (success) begin
                    state <= NORMAL;
                    level <= 0;
                end else if (failed) begin
                    state <= QUIET;
                    remaining <= delay_count;
                    if (level < 4)
                        level <= level + 1'b1;
                end
            end
            default: state <= NORMAL;
        endcase
    end
end

// Clearing the published counters never shortens a physical rest.
always @(posedge clk) begin
    if (rst || clear_stats) begin
        recoveries <= 0;
        outages <= 0;
    end else begin
        if (state == WAIT_RESULT && success && recoveries != 255)
            recoveries <= recoveries + 1'b1;
        if (trip && outages != 255)
            outages <= outages + 1'b1;
    end
end
endmodule
`default_nettype wire
