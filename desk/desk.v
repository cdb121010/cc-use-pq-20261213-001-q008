`default_nettype none
module desk (
    input wire clk,
    input wire rst,
    input wire cmd_valid,
    input wire [63:0] cmd,
    output wire cmd_ready,
    output reg ack_valid,
    input wire ack_ready,
    output reg [63:0] ack,
    input wire [3:0] waiting,
    input wire [3:0] active,
    input wire [3:0] finished,
    input wire [31:0] tags,
    input wire [31:0] ages,
    input wire [3:0] retried,
    input wire busy,
    input wire offer,
    input wire [7:0] flight,
    input wire [3:0] group_mask,
    input wire [7:0] zone,
    input wire [3:0] last_index,
    input wire [55:0] page_data,
    input wire [55:0] history_data,
    input wire history_valid,
    input wire [3:0] history_size,
    output wire [3:0] admit,
    output wire [3:0] cancel,
    output wire take_snapshot,
    output wire clear_stats,
    output reg [7:0] gap_limit,
    output reg [7:0] age_limit,
    output reg [3:0] gather,
    output reg paused,
    output wire [2:0] page,
    output wire [2:0] history_index,
    input wire cooling,
    input wire probation,
    input wire [7:0] remaining,
    input wire [2:0] level,
    input wire [7:0] streak,
    input wire [2:0] last_fault,
    input wire [7:0] recoveries,
    input wire [7:0] outages,
    input wire [11:0] pending,
    input wire [11:0] enables,
    input wire [7:0] block_age,
    input wire [7:0] offer_age,
    input wire [7:0] blocked_limit,
    input wire [7:0] offer_limit,
    output wire write_mask,
    output wire ack_events
);

localparam STATUS = 4'h0;
localparam BOOK = 4'h1;
localparam DROP = 4'h2;
localparam TUNE = 4'h3;
localparam HOLD = 4'h4;
localparam FREEZE = 4'h5;
localparam READ_PAGE = 4'h6;
localparam ZERO = 4'h7;
localparam TRACE = 4'h8;
localparam LOOK = 4'h9;

localparam HEALTH = 4'ha;
localparam MASK = 4'hb;
localparam ACK_IRQ = 4'hc;
localparam EVENTS = 4'hd;

localparam OK = 4'd0;
localparam INVALID = 4'd1;
localparam OCCUPIED = 4'd2;
localparam STOPPED = 4'd3;
localparam NOT_WAITING = 4'd4;
localparam TAG_MISMATCH = 4'd5;
localparam NOT_EMPTY = 4'd6;
localparam NO_RECORD = 4'd7;

wire [3:0] op = cmd[63:60];
wire [1:0] who = cmd[59:58];
wire [7:0] label_id = cmd[57:50];
wire [4:0] extent = {1'b0,cmd[41:38]} + 5'd1;
wire [4:0] floor_count = cmd[37:33];
wire [3:0] present = waiting | active | finished;
wire [7:0] tag_now = tags[who*8 +: 8];
wire [7:0] age_now = ages[who*8 +: 8];
wire [3:0] selected = 4'b0001 << who;
wire empty = !(|present) && !busy;

reg [3:0] status_code;
reg [55:0] detail;
wire fire = cmd_ready && cmd_valid;
wire success = fire && status_code == OK;

assign write_mask = success && op == MASK;
assign ack_events = success && op == ACK_IRQ;
assign page = cmd[2:0];
assign history_index = cmd[2:0];
assign cmd_ready = !rst && (!ack_valid || ack_ready);
assign admit = (success && op == BOOK) ? selected : 4'b0;
assign cancel = (success && op == DROP) ? selected : 4'b0;
assign take_snapshot = success && op == FREEZE;
assign clear_stats = success && op == ZERO;

// Reads observe the state just before the command edge. Failed writes
// return the current owner rather than echoing an unaccepted tag.
always @* begin
    status_code = OK;
    detail = 56'b0;
    case (op)
        STATUS: begin
            detail[3:0] = waiting;
            detail[7:4] = active;
            detail[11:8] = finished;
            detail[12] = busy;
            detail[13] = offer;
            detail[14] = paused;
            detail[15] = empty;
            detail[23:16] = flight;
            detail[31:24] = zone;
            detail[35:32] = last_index;
            detail[39:36] = group_mask;
            detail[43:40] = history_size;
            detail[47:44] = retried;
        end
        BOOK: begin
            detail[1:0] = who;
            detail[9:2] = label_id;
            if (floor_count == 0 || floor_count > extent || |cmd[6:0])
                status_code = INVALID;
            else if (paused)
                status_code = STOPPED;
            else if (present[who]) begin
                status_code = OCCUPIED;
                detail[9:2] = tag_now;
            end
        end
        DROP: begin
            detail[1:0] = who;
            detail[9:2] = tag_now;
            if (!present[who] || !waiting[who])
                status_code = NOT_WAITING;
            else if (tag_now != label_id)
                status_code = TAG_MISMATCH;
        end
        TUNE: begin
            detail[7:0] = gap_limit;
            detail[15:8] = age_limit;
            detail[19:16] = gather;
            if (|cmd[59:20] || cmd[7:0] < 2 ||
                cmd[15:8] <= {4'b0,cmd[19:16]})
                status_code = INVALID;
            else if (!empty)
                status_code = NOT_EMPTY;
        end
        HOLD: begin
            detail[0] = paused;
            if (|cmd[59:1])
                status_code = INVALID;
        end
        FREEZE: detail[0] = empty;
        READ_PAGE: begin
            detail = page_data[55:0];
            if (|cmd[59:3])
                status_code = INVALID;
        end
        ZERO: begin
            if (!empty)
                status_code = NOT_EMPTY;
        end
        TRACE: begin
            detail = history_data[55:0];
            if (|cmd[59:3])
                status_code = INVALID;
            else if (!history_valid)
                status_code = NO_RECORD;
        end
        LOOK: begin
            detail[1:0] = who;
            detail[2] = waiting[who];
            detail[3] = active[who];
            detail[4] = finished[who];
            detail[5] = retried[who];
            if (present[who]) begin
                detail[13:6] = tag_now;
                detail[21:14] = age_now;
            end
        end
        HEALTH: begin
            detail[0] = cooling;
            detail[1] = probation;
            detail[9:2] = remaining;
            detail[12:10] = level;
            detail[20:13] = streak;
            detail[23:21] = last_fault;
            detail[31:24] = recoveries;
            detail[39:32] = outages;
        end
        MASK: begin
            detail[11:0] = enables;
            detail[19:12] = blocked_limit;
            detail[27:20] = offer_limit;
            if (|cmd[59:28] || cmd[19:12] == 0 || cmd[27:20] == 0)
                status_code = INVALID;
        end
        ACK_IRQ: begin
            detail[11:0] = pending;
            if (|cmd[59:12])
                status_code = INVALID;
        end
        EVENTS: begin
            detail[11:0] = pending;
            detail[23:12] = enables;
            detail[31:24] = block_age;
            detail[39:32] = offer_age;
            detail[47:40] = blocked_limit;
            detail[55:48] = offer_limit;
        end
        default: status_code = INVALID;
    endcase
end

always @(posedge clk) begin
    if (rst) begin
        ack_valid <= 0;
        ack <= 0;
        gap_limit <= 8'd16;
        age_limit <= 8'd32;
        gather <= 4'd3;
        paused <= 0;
    end else begin
        if (ack_valid && ack_ready)
            ack_valid <= 0;
        if (fire) begin
            ack <= {op,status_code,detail};
            ack_valid <= 1;
        end
        if (success && op == TUNE) begin
            gap_limit <= cmd[7:0];
            age_limit <= cmd[15:8];
            gather <= cmd[19:16];
        end
        if (success && op == HOLD)
            paused <= cmd[0];
    end
end
endmodule
`default_nettype wire
