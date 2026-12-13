`default_nettype none
module delivery (
    input wire clk,
    input wire rst,
    input wire [3:0] finished,
    input wire [639:0] reports,
    input wire out_ready,
    output wire out_valid,
    output reg [1:0] out_client,
    output wire [31:0] out_data,
    output wire out_first,
    output wire out_last,
    output wire [3:0] release_slot,
    output wire backed,
    output wire delivered,
    output wire [2:0] word_index
);

reg locked;
reg [1:0] first_choice;
reg [2:0] position;
reg [1:0] pick;
reg [31:0] payload;
wire [159:0] record = reports[out_client*160 +: 160];
wire advance = out_ready && out_valid;
wire [1:0] next_one = first_choice + 2'd1;
wire [1:0] next_two = first_choice + 2'd2;
wire [1:0] next_three = first_choice + 2'd3;

assign word_index = position;
assign out_valid = !rst && locked;
assign out_first = out_valid && position == 0;
assign out_last = out_valid && position == 4;
assign out_data = out_valid ? payload : 32'd0;
assign backed = out_valid && !out_ready;
assign delivered = out_last && out_ready;
assign release_slot = delivered ? (4'b0001 << out_client) : 4'b0;

always @* begin
    if (finished[first_choice])
        pick = first_choice;
    else if (finished[next_one])
        pick = next_one;
    else if (finished[next_two])
        pick = next_two;
    else
        pick = next_three;
    case (position)
        0: payload = record[31:0];
        1: payload = record[63:32];
        2: payload = record[95:64];
        3: payload = record[127:96];
        4: payload = record[159:128];
        default: payload = 0;
    endcase
end

// The report stays in its source ticket throughout the transfer.
// Advance the service pointer only on the accepted trailer.
always @(posedge clk) begin
    if (rst) begin
        locked <= 0;
        first_choice <= 0;
        out_client <= 0;
        position <= 0;
    end else if (!locked) begin
        if (|finished) begin
            out_client <= pick;
            locked <= 1;
        end
    end else if (advance) begin
        if (out_last) begin
            position <= 0;
            locked <= 0;
            first_choice <= out_client + 2'd1;
        end else begin
            position <= position + 1'b1;
        end
    end
end
endmodule
`default_nettype wire
