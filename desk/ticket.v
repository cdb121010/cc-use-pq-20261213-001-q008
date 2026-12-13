`default_nettype none
module ticket (
    input wire clk,
    input wire rst,
    input wire admit,
    input wire cancel,
    input wire [63:0] cmd,
    input wire chosen,
    input wire complete,
    input wire release_slot,
    input wire [7:0] flight,
    input wire [2:0] fault,
    input wire [4:0] good_count,
    input wire [4:0] bad_count,
    input wire [15:0] total,
    input wire [11:0] minimum,
    input wire [11:0] maximum,
    input wire [3:0] min_at,
    input wire [3:0] max_at,
    input wire [4:0] longest_gap,
    input wire [11:0] peak_step,
    input wire [3:0] step_at,
    input wire [15:0] coverage,
    input wire [11:0] spread,
    input wire [15:0] variation,
    output wire waiting,
    output wire active,
    output wire finished,
    output reg urgent,
    output reg retried,
    output reg [7:0] tags,
    output reg [7:0] tiles,
    output reg [3:0] lengths,
    output reg [7:0] ages,
    output wire requeue,
    output wire settled_ok,
    output wire settled_bad,
    output wire alarm_hit,
    output reg [159:0] reports
);

localparam EMPTY = 2'd0;
localparam LINE = 2'd1;
localparam PROBING = 2'd2;
localparam READY = 2'd3;

localparam SHORT = 3'd5;
localparam WIDE = 3'd6;

reg [1:0] state;
reg [4:0] required_count;
reg [11:0] alert_level;
reg [11:0] span_limit;
reg retry_allowed;

assign waiting = state == LINE;
assign active = state == PROBING;
assign finished = state == READY;

wire [2:0] outcome = fault != 0 ? fault :
    good_count < required_count ? SHORT :
    spread > span_limit ? WIDE : 3'b0;
wire resolving = complete && active;
wire valid_stats = fault == 0;
wire above = maximum >= alert_level;

assign requeue = resolving && outcome != 0 &&
    retry_allowed && !retried;
assign settled_ok = resolving && outcome == 0;
assign settled_bad = resolving && outcome != 0 && !requeue;
assign alarm_hit = settled_ok && above;

// Only quality rejections may show sample statistics. In particular
// the last sample is included before the CRC decision becomes visible.
reg [159:0] receipt;
always @* begin
    receipt = 0;
    receipt[7:0] = tags;
    receipt[15:8] = tiles;
    receipt[23:16] = flight;
    receipt[26:24] = outcome;
    receipt[27] = retried;
    receipt[28] = above && (outcome == 0);
    receipt[29] = urgent;
    receipt[30] = valid_stats;
    if (valid_stats) begin
        receipt[36:32] = good_count;
        receipt[41:37] = bad_count;
        receipt[46:42] = longest_gap;
        receipt[63:48] = total;
        receipt[75:64] = minimum;
        receipt[87:76] = maximum;
        receipt[91:88] = min_at;
        receipt[95:92] = max_at;
        receipt[111:96] = coverage;
        receipt[123:112] = peak_step;
        receipt[127:124] = step_at;
        receipt[143:128] = variation;
    end
    receipt[151:144] = ages;
    receipt[155:152] = lengths;
end

always @(posedge clk) begin
    if (rst) begin
        state <= EMPTY;
        tags <= 0;
        tiles <= 0;
        lengths <= 0;
        required_count <= 0;
        alert_level <= 0;
        span_limit <= 0;
        retry_allowed <= 0;
        urgent <= 0;
        retried <= 0;
        ages <= 0;
        reports <= 0;
    end else begin
        case (state)
            EMPTY: begin
                if (admit) begin
                    tags <= cmd[57:50];
                    tiles <= cmd[49:42];
                    lengths <= cmd[41:38];
                    required_count <= cmd[37:33];
                    alert_level <= cmd[32:21];
                    span_limit <= cmd[20:9];
                    retry_allowed <= cmd[8];
                    urgent <= cmd[7];
                    retried <= 0;
                    ages <= 0;
                    state <= LINE;
                end
            end
            LINE: begin
                if (cancel) begin
                    state <= EMPTY;
                    retried <= 0;
                end else if (chosen) begin
                    state <= PROBING;
                end else if (ages != 8'hff) begin
                    ages <= ages + 1'b1;
                end
            end
            PROBING: begin
                if (requeue) begin
                    retried <= 1;
                    state <= LINE;
                end else if (resolving) begin
                    reports <= receipt;
                    state <= READY;
                end
            end
            READY: begin
                if (release_slot) begin
                    state <= EMPTY;
                    retried <= 0;
                end
            end
            default: state <= EMPTY;
        endcase
    end
end
endmodule
`default_nettype wire
