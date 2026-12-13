`default_nettype none
module journal (
    input wire clk,
    input wire rst,
    input wire clear_stats,
    input wire complete,
    input wire [7:0] flight,
    input wire [7:0] zone,
    input wire [3:0] last_index,
    input wire [3:0] group_mask,
    input wire [2:0] fault,
    input wire [7:0] duration,
    input wire [4:0] good_count,
    input wire [7:0] check_value,
    input wire [3:0] requeue,
    input wire [3:0] settled_bad,
    input wire [3:0] alarm_hit,
    input wire [2:0] history_index,
    output wire [55:0] history_data,
    output wire history_valid,
    output reg [3:0] history_size
);

reg [55:0] entries [0:7];
reg [2:0] next_free;
wire [2:0] location = next_free - 3'd1 - history_index;
assign history_valid = {1'b0,history_index} < history_size;
assign history_data = history_valid ? entries[location] : 56'd0;

// One physical scan gets one journal entry, even if nobody accepted
// its quality. Unwritten memory never appears on the command port.
wire [55:0] summary;
assign summary[7:0] = flight;
assign summary[15:8] = zone;
assign summary[19:16] = last_index;
assign summary[23:20] = group_mask;
assign summary[26:24] = fault;
assign summary[31:27] = good_count;
assign summary[39:32] = duration;
assign summary[43:40] = requeue;
assign summary[47:44] = settled_bad;
assign summary[51:48] = alarm_hit;
assign summary[55:52] = check_value[7:4] ^ check_value[3:0];

always @(posedge clk) begin
    if (rst || clear_stats) begin
        next_free <= 0;
        history_size <= 0;
    end else if (complete) begin
        entries[next_free] <= summary;
        next_free <= next_free + 1'b1;
        if (history_size < 8)
            history_size <= history_size + 1'b1;
    end
end
endmodule
`default_nettype wire
