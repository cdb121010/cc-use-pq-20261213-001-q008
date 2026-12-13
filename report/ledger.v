`default_nettype none
module ledger (
    input wire clk,
    input wire rst,
    input wire clear_stats,
    input wire take_snapshot,
    input wire [2:0] page,
    input wire [3:0] admit,
    input wire [3:0] cancel,
    input wire [3:0] chosen,
    input wire [3:0] requeue,
    input wire [3:0] settled_ok,
    input wire [3:0] settled_bad,
    input wire [3:0] alarm_hit,
    input wire [3:0] waiting,
    input wire [3:0] finished,
    input wire [3:0] expired,
    input wire [3:0] active,
    input wire issue,
    input wire launched,
    input wire complete,
    input wire [2:0] fault,
    input wire stale,
    input wire record_point,
    input wire point_good,
    input wire backed,
    input wire delivered,
    input wire offer,
    input wire busy,
    input wire paused,
    input wire cooling,
    output wire [55:0] page_data
);

function [2:0] members;
    input [3:0] mask;
    begin
        members = {2'b0,mask[0]} + {2'b0,mask[1]} +
                  {2'b0,mask[2]} + {2'b0,mask[3]};
    end
endfunction

// Every field saturates independently. The snapshot is taken before
// any event on its edge so the eight pages have the same cut.
function [15:0] bump;
    input [15:0] previous;
    input [2:0] step;
    reg [16:0] extended;
    begin
        extended = {1'b0,previous} + {14'b0,step};
        bump = extended[16] ? 16'hffff : extended[15:0];
    end
endfunction

reg [15:0] booked;
reg [15:0] removed;
reg [15:0] signed_off;
reg [15:0] trips;
reg [15:0] piggyback;
reg [15:0] repeats;
reg [15:0] passed;
reg [15:0] denied;
reg [15:0] raised;
reg [15:0] good_points;
reg [15:0] bad_points;
reg [15:0] late_points;
reg [15:0] ordering;
reg [15:0] damaged;
reg [15:0] stalled;
reg [15:0] requesting;
reg [15:0] report_wait;
reg [15:0] occupied;
reg [15:0] age_priority;
reg [15:0] disabled;
reg [15:0] resting;
reg [15:0] ticks;
reg [15:0] reserved;
reg [2:0] peak_line;
reg [2:0] peak_ready;
reg [2:0] peak_outstanding;
reg [7:0] generation;
reg [55:0] saved [0:7];

wire [2:0] queue_size = members(waiting);
wire [2:0] blocked_size = members(finished);
wire [2:0] load_size = members(waiting | active | finished);
wire [2:0] shared = issue ? members(chosen) - 3'd1 : 0;
wire age_win = issue && |(expired & chosen);
wire bad_form = complete && (fault == 1 || fault == 2);
wire checksum_error = complete && fault == 3;
wire timed_out = complete && fault == 4;
assign page_data = saved[page];

always @(posedge clk) begin
    if (rst || clear_stats) begin
        booked <= 0;
        removed <= 0;
        signed_off <= 0;
        trips <= 0;
        piggyback <= 0;
        repeats <= 0;
        passed <= 0;
        denied <= 0;
        raised <= 0;
        good_points <= 0;
        bad_points <= 0;
        late_points <= 0;
        ordering <= 0;
        damaged <= 0;
        stalled <= 0;
        requesting <= 0;
        report_wait <= 0;
        occupied <= 0;
        age_priority <= 0;
        disabled <= 0;
        resting <= 0;
        ticks <= 0;
        reserved <= 0;
        peak_line <= 0;
        peak_ready <= 0;
        peak_outstanding <= 0;
    end else begin
        booked <= bump(booked,members(admit));
        removed <= bump(removed,members(cancel));
        signed_off <= bump(signed_off,{2'b0,delivered});
        trips <= bump(trips,{2'b0,launched});
        piggyback <= bump(piggyback,shared);
        repeats <= bump(repeats,members(requeue));
        passed <= bump(passed,members(settled_ok));
        denied <= bump(denied,members(settled_bad));
        raised <= bump(raised,members(alarm_hit));
        good_points <= bump(good_points,{2'b0,record_point && point_good});
        bad_points <= bump(bad_points,{2'b0,record_point && !point_good});
        late_points <= bump(late_points,{2'b0,stale});
        ordering <= bump(ordering,{2'b0,bad_form});
        damaged <= bump(damaged,{2'b0,checksum_error});
        stalled <= bump(stalled,{2'b0,timed_out});
        requesting <= bump(requesting,{2'b0,offer && !launched});
        report_wait <= bump(report_wait,{2'b0,backed});
        occupied <= bump(occupied,{2'b0,busy});
        age_priority <= bump(age_priority,{2'b0,age_win});
        disabled <= bump(disabled,{2'b0,paused});
        resting <= bump(resting,{2'b0,cooling});
        ticks <= bump(ticks,3'd1);
        reserved <= bump(reserved,{2'b0,issue});
        if (queue_size > peak_line)
            peak_line <= queue_size;
        if (blocked_size > peak_ready)
            peak_ready <= blocked_size;
        if (load_size > peak_outstanding)
            peak_outstanding <= load_size;
    end
end

integer p;
wire [7:0] stamp = generation + 1'b1;
always @(posedge clk) begin
    if (rst || clear_stats) begin
        generation <= 0;
        for (p = 0; p < 8; p = p + 1)
            saved[p] <= 0;
    end else if (take_snapshot) begin
        generation <= stamp;
        saved[0] <= {stamp,signed_off,removed,booked};
        saved[1] <= {stamp,repeats,piggyback,trips};
        saved[2] <= {stamp,raised,denied,passed};
        saved[3] <= {stamp,late_points,bad_points,good_points};
        saved[4] <= {stamp,stalled,damaged,ordering};
        saved[5] <= {stamp,occupied,report_wait,requesting};
        saved[6] <= {stamp,resting,disabled,age_priority};
        saved[7] <= {stamp,7'd0,peak_outstanding,peak_ready,
                     peak_line,reserved,ticks};
    end
end
endmodule
`default_nettype wire
