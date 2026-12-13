`default_nettype none
module probe_link (
    input wire clk,
    input wire rst,
    input wire issue,
    input wire [3:0] chosen,
    input wire [7:0] chosen_zone,
    input wire [3:0] chosen_last,
    input wire [7:0] gap_limit,
    output wire busy,
    output wire offer,
    input wire probe_ready,
    output reg [7:0] flight,
    output reg [3:0] group_mask,
    output reg [7:0] zone,
    output reg [3:0] last_index,
    input wire point_valid,
    output wire point_ready,
    input wire [7:0] point_id,
    input wire [3:0] point_index,
    input wire [11:0] point_value,
    input wire point_good,
    input wire point_last,
    input wire [7:0] point_check,
    output wire begin_scan,
    output wire record_point,
    output wire stale,
    output wire complete,
    output reg [2:0] fault,
    output reg [7:0] check_value,
    output reg [7:0] duration,
    output reg [3:0] expected_index,
    output wire launched
);

localparam IDLE = 2'd0;
localparam PRESENT = 2'd1;
localparam RECEIVE = 2'd2;
localparam SEAL = 2'd3;

localparam CLEAN = 3'd0;
localparam ORDER = 3'd1;
localparam FRAMING = 3'd2;
localparam CORRUPT = 3'd3;
localparam SILENT = 3'd4;

reg [1:0] phase;
reg [7:0] gaps;
wire incoming = point_valid && point_ready;
wire ours = incoming && (point_id == flight);
wire aligned = point_index == expected_index;
wire at_end = expected_index == last_index;
wire framed = point_last == at_end;

assign busy = phase != IDLE;
assign offer = phase == PRESENT && !rst;
assign launched = offer && probe_ready;
assign point_ready = phase == RECEIVE && !rst;
assign begin_scan = launched;
assign stale = incoming && !ours;
assign record_point = ours && aligned && framed;
assign complete = phase == SEAL && !rst;

// CRC-8, poly 07, zero seed. Feed the 17 bits MSB first,
// including the value carried by an invalid physical sample.
function [7:0] advance;
    input [7:0] prior;
    input [16:0] fields;
    integer b;
    reg [7:0] state;
    reg feedback;
    begin
        state = prior;
        for (b = 16; b >= 0; b = b - 1) begin
            feedback = state[7] ^ fields[b];
            state = {state[6:0],1'b0};
            if (feedback)
                state = state ^ 8'h07;
        end
        advance = state;
    end
endfunction

wire [7:0] next_check = advance(check_value,
    {point_index,point_good,point_value});

always @(posedge clk) begin
    if (rst) begin
        phase <= IDLE;
        flight <= 0;
        group_mask <= 0;
        zone <= 0;
        last_index <= 0;
        expected_index <= 0;
        check_value <= 0;
        duration <= 0;
        fault <= CLEAN;
        gaps <= 0;
    end else begin
        case (phase)
            IDLE: begin
                if (issue) begin
                    flight <= flight + 1'b1;
                    group_mask <= chosen;
                    zone <= chosen_zone;
                    last_index <= chosen_last;
                    phase <= PRESENT;
                    fault <= CLEAN;
                    duration <= 0;
                end
            end
            PRESENT: begin
                if (launched) begin
                    phase <= RECEIVE;
                    expected_index <= 0;
                    gaps <= 0;
                    check_value <= 0;
                end
            end
            RECEIVE: begin
                if (duration != 8'hff)
                    duration <= duration + 1'b1;
                if (ours) begin
                    gaps <= 0;
                    if (!aligned) begin
                        phase <= SEAL;
                        fault <= ORDER;
                    end else if (!framed) begin
                        phase <= SEAL;
                        fault <= FRAMING;
                    end else begin
                        check_value <= next_check;
                        if (at_end) begin
                            phase <= SEAL;
                            if (point_check != next_check)
                                fault <= CORRUPT;
                        end else begin
                            expected_index <= expected_index + 1'b1;
                        end
                    end
                end else if (gaps == gap_limit - 1'b1) begin
                    phase <= SEAL;
                    fault <= SILENT;
                end else begin
                    gaps <= gaps + 1'b1;
                end
            end
            SEAL: begin
                phase <= IDLE;
                group_mask <= 0;
            end
            default: phase <= IDLE;
        endcase
    end
end
endmodule
`default_nettype wire
