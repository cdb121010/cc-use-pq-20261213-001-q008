`default_nettype none
module grant (
    input wire clk,
    input wire rst,
    input wire [3:0] waiting,
    input wire [3:0] urgent,
    input wire [3:0] cancel,
    input wire [31:0] tiles,
    input wire [15:0] lengths,
    input wire [31:0] ages,
    input wire [7:0] age_limit,
    input wire [3:0] gather,
    input wire busy,
    output wire issue,
    output reg [3:0] chosen,
    output reg [7:0] chosen_zone,
    output reg [3:0] chosen_last,
    output reg [1:0] leader,
    output wire [3:0] expired
);

reg [1:0] cursor;
wire [3:0] pool = waiting & ~cancel;
wire [3:0] boosted = urgent & pool;
wire [3:0] settled;
genvar n;
generate
    for (n = 0; n < 4; n = n + 1) begin : age_classes
        wire [7:0] age = ages[n*8 +: 8];
        assign expired[n] = pool[n] && age >= age_limit;
        assign settled[n] = pool[n] && age >= {4'b0,gather};
    end
endgenerate
wire [3:0] eligible = |expired ? expired :
                      |boosted ? boosted : settled;
assign issue = !rst && !busy && |eligible;

// Rotate only after a reservation. Backpressure on the physical
// interface must not consume turns or change an offered request.
wire [7:0] doubled = {eligible,eligible};
wire [3:0] rotated = doubled >> cursor;
reg [1:0] displacement;
integer k;
always @* begin
    if (rotated[0])
        displacement = 0;
    else if (rotated[1])
        displacement = 1;
    else if (rotated[2])
        displacement = 2;
    else
        displacement = 3;
    leader = cursor + displacement;
    chosen_zone = tiles[leader*8 +: 8];
    chosen_last = lengths[leader*4 +: 4];
    chosen = 0;
    for (k = 0; k < 4; k = k + 1) begin
        if (issue && pool[k] &&
            tiles[k*8 +: 8] == chosen_zone &&
            lengths[k*4 +: 4] == chosen_last)
            chosen[k] = 1'b1;
    end
end

always @(posedge clk) begin
    if (rst)
        cursor <= 0;
    else if (issue)
        cursor <= leader + 2'd1;
end
endmodule
`default_nettype wire
