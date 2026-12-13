`default_nettype none
module notifier (
    input wire clk,
    input wire rst,
    input wire trip,
    input wire stale,
    input wire backed,
    input wire offer,
    input wire launched,
    input wire delivered,
    input wire complete,
    input wire [2:0] fault,
    input wire [3:0] alarm_hit,
    input wire [3:0] settled_bad,
    input wire [3:0] requeue,
    input wire [3:0] expired,
    input wire [3:0] finished,
    input wire paused,
    input wire busy,
    input wire [3:0] waiting,
    input wire write_mask,
    input wire ack_events,
    input wire [63:0] cmd,
    output wire irq,
    output reg [11:0] pending,
    output reg [11:0] enables,
    output reg [7:0] block_age,
    output reg [7:0] offer_age,
    output reg [7:0] blocked_limit,
    output reg [7:0] offer_limit
);

wire [11:0] causes;
wire no_work = !(|waiting) && !(|finished) && !busy;
reg was_drained;
reg was_expired;
reg signalled_block;
reg signalled_offer;
wire draining_done = paused && no_work;

assign irq = !rst && |(pending & enables);
assign causes[0] = |alarm_hit;
assign causes[1] = |settled_bad;
assign causes[2] = |requeue;
assign causes[3] = complete && fault != 0;
assign causes[4] = stale;
assign causes[5] = trip;
assign causes[6] = |expired && !was_expired;
assign causes[7] = draining_done && !was_drained;
assign causes[8] = backed && !signalled_block &&
                   block_age >= blocked_limit - 1'b1;
assign causes[9] = offer && !launched && !signalled_offer &&
                   offer_age >= offer_limit - 1'b1;
assign causes[10] = delivered;
assign causes[11] = complete;

wire [11:0] clear_mask = ack_events ? cmd[11:0] : 12'd0;

// Events are recorded even when masked. A fresh cause has priority
// over a clear of the same bit at the same rising edge.
always @(posedge clk) begin
    if (rst) begin
        pending <= 0;
        enables <= 0;
        blocked_limit <= 8'd32;
        offer_limit <= 8'd32;
        was_drained <= 0;
        was_expired <= 0;
    end else begin
        was_drained <= draining_done;
        was_expired <= |expired;
        pending <= (pending & ~clear_mask) | causes;
        if (write_mask) begin
            enables <= cmd[11:0];
            blocked_limit <= cmd[19:12];
            offer_limit <= cmd[27:20];
        end
    end
end

// A stall raises at most one edge until a transfer or idle cycle.
// Reprogramming a threshold does not manufacture a second event.
always @(posedge clk) begin
    if (rst || !backed) begin
        block_age <= 0;
        signalled_block <= 0;
    end else begin
        if (block_age != 255)
            block_age <= block_age + 1'b1;
        if (causes[8])
            signalled_block <= 1;
    end
end

always @(posedge clk) begin
    if (rst || !offer || launched) begin
        offer_age <= 0;
        signalled_offer <= 0;
    end else begin
        if (offer_age != 255)
            offer_age <= offer_age + 1'b1;
        if (causes[9])
            signalled_offer <= 1;
    end
end
endmodule
`default_nettype wire
