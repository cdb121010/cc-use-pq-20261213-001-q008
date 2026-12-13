`default_nettype none
module meter (
    input wire clk,
    input wire rst,
    input wire begin_scan,
    input wire record_point,
    input wire [3:0] point_index,
    input wire point_good,
    input wire [11:0] point_value,
    output reg [4:0] good_count,
    output reg [4:0] bad_count,
    output reg [15:0] total,
    output reg [11:0] minimum,
    output reg [11:0] maximum,
    output reg [3:0] min_at,
    output reg [3:0] max_at,
    output reg [4:0] longest_gap,
    output reg [11:0] peak_step,
    output reg [3:0] step_at,
    output reg [15:0] coverage,
    output wire [11:0] spread,
    output reg [15:0] variation
);

reg [11:0] previous;
reg attached;
reg [4:0] invalid_run;

wire [11:0] delta = previous >= point_value ?
    previous - point_value : point_value - previous;
wire [4:0] extended = invalid_run + 1'b1;
assign spread = maximum - minimum;

// A missing point breaks adjacency. Tied extrema and steps keep
// their earliest index; a zero step has no location.
always @(posedge clk) begin
    if (rst || begin_scan) begin
        good_count <= 0;
        bad_count <= 0;
        total <= 0;
        minimum <= 0;
        maximum <= 0;
        min_at <= 0;
        max_at <= 0;
        previous <= 0;
        attached <= 0;
        invalid_run <= 0;
        longest_gap <= 0;
        peak_step <= 0;
        step_at <= 0;
        coverage <= 0;
        variation <= 0;
    end else if (record_point) begin
        if (point_good) begin
            good_count <= good_count + 1'b1;
            total <= total + {4'b0,point_value};
            coverage[point_index] <= 1;
            invalid_run <= 0;
            if (good_count == 0 || point_value < minimum) begin
                minimum <= point_value;
                min_at <= point_index;
            end
            if (good_count == 0 || point_value > maximum) begin
                maximum <= point_value;
                max_at <= point_index;
            end
            if (attached) begin
                variation <= variation + {4'b0,delta};
                if (delta > peak_step) begin
                    peak_step <= delta;
                    step_at <= point_index;
                end
            end
            previous <= point_value;
            attached <= 1;
        end else begin
            bad_count <= bad_count + 1'b1;
            invalid_run <= extended;
            if (extended > longest_gap)
                longest_gap <= extended;
            attached <= 0;
        end
    end
end
endmodule
`default_nettype wire
