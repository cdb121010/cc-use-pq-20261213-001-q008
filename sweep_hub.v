`default_nettype none
module sweep_hub (
    input wire clk,
    input wire rst,
    input wire cmd_valid,
    output wire cmd_ready,
    input wire [63:0] cmd,
    output wire ack_valid,
    input wire ack_ready,
    output wire [63:0] ack,
    output wire offer,
    input wire probe_ready,
    output wire [7:0] flight,
    output wire [7:0] zone,
    output wire [3:0] last_index,
    input wire point_valid,
    output wire point_ready,
    input wire [7:0] point_id,
    input wire [3:0] point_index,
    input wire [11:0] point_value,
    input wire point_good,
    input wire point_last,
    input wire [7:0] point_check,
    output wire out_valid,
    input wire out_ready,
    output wire [1:0] out_client,
    output wire out_first,
    output wire out_last,
    output wire [31:0] out_data,
    output wire irq
);

wire [3:0] waiting;
wire [3:0] active;
wire [3:0] finished;
wire [31:0] tags;
wire [31:0] ages;
wire [3:0] retried;
wire busy;
wire [3:0] group_mask;
wire [55:0] page_data;
wire [55:0] history_data;
wire history_valid;
wire [3:0] history_size;
wire [3:0] admit;
wire [3:0] cancel;
wire take_snapshot;
wire clear_stats;
wire [7:0] gap_limit;
wire [7:0] age_limit;
wire [3:0] gather;
wire paused;
wire [2:0] page;
wire [2:0] history_index;
wire cooling;
wire probation;
wire [7:0] remaining;
wire [2:0] level;
wire [7:0] streak;
wire [2:0] last_fault;
wire [7:0] recoveries;
wire [7:0] outages;
wire [11:0] pending;
wire [11:0] enables;
wire [7:0] block_age;
wire [7:0] offer_age;
wire [7:0] blocked_limit;
wire [7:0] offer_limit;
wire write_mask;
wire ack_events;
wire [3:0] urgent;
wire [31:0] tiles;
wire [15:0] lengths;
wire issue;
wire [3:0] chosen;
wire [7:0] chosen_zone;
wire [3:0] chosen_last;
wire [1:0] leader;
wire [3:0] expired;
wire begin_scan;
wire record_point;
wire stale;
wire complete;
wire [2:0] fault;
wire [7:0] check_value;
wire [7:0] duration;
wire [3:0] expected_index;
wire launched;
wire [4:0] good_count;
wire [4:0] bad_count;
wire [15:0] total;
wire [11:0] minimum;
wire [11:0] maximum;
wire [3:0] min_at;
wire [3:0] max_at;
wire [4:0] longest_gap;
wire [11:0] peak_step;
wire [3:0] step_at;
wire [15:0] coverage;
wire [11:0] spread;
wire [15:0] variation;
wire [3:0] release_slot;
wire [3:0] requeue;
wire [3:0] settled_ok;
wire [3:0] settled_bad;
wire [3:0] alarm_hit;
wire [639:0] reports;
wire backed;
wire delivered;
wire [2:0] word_index;
wire trip;

desk u_desk (
    .clk(clk),
    .rst(rst),
    .cmd_valid(cmd_valid),
    .cmd(cmd),
    .cmd_ready(cmd_ready),
    .ack_valid(ack_valid),
    .ack_ready(ack_ready),
    .ack(ack),
    .waiting(waiting),
    .active(active),
    .finished(finished),
    .tags(tags),
    .ages(ages),
    .retried(retried),
    .busy(busy),
    .offer(offer),
    .flight(flight),
    .group_mask(group_mask),
    .zone(zone),
    .last_index(last_index),
    .page_data(page_data),
    .history_data(history_data),
    .history_valid(history_valid),
    .history_size(history_size),
    .admit(admit),
    .cancel(cancel),
    .take_snapshot(take_snapshot),
    .clear_stats(clear_stats),
    .gap_limit(gap_limit),
    .age_limit(age_limit),
    .gather(gather),
    .paused(paused),
    .page(page),
    .history_index(history_index),
    .cooling(cooling),
    .probation(probation),
    .remaining(remaining),
    .level(level),
    .streak(streak),
    .last_fault(last_fault),
    .recoveries(recoveries),
    .outages(outages),
    .pending(pending),
    .enables(enables),
    .block_age(block_age),
    .offer_age(offer_age),
    .blocked_limit(blocked_limit),
    .offer_limit(offer_limit),
    .write_mask(write_mask),
    .ack_events(ack_events)
);

grant u_grant (
    .clk(clk),
    .rst(rst),
    .waiting(waiting),
    .urgent(urgent),
    .cancel(cancel),
    .tiles(tiles),
    .lengths(lengths),
    .ages(ages),
    .age_limit(age_limit),
    .gather(gather),
    .busy(busy | cooling),
    .issue(issue),
    .chosen(chosen),
    .chosen_zone(chosen_zone),
    .chosen_last(chosen_last),
    .leader(leader),
    .expired(expired)
);

probe_link u_probe_link (
    .clk(clk),
    .rst(rst),
    .issue(issue),
    .chosen(chosen),
    .chosen_zone(chosen_zone),
    .chosen_last(chosen_last),
    .gap_limit(gap_limit),
    .busy(busy),
    .offer(offer),
    .probe_ready(probe_ready),
    .flight(flight),
    .group_mask(group_mask),
    .zone(zone),
    .last_index(last_index),
    .point_valid(point_valid),
    .point_ready(point_ready),
    .point_id(point_id),
    .point_index(point_index),
    .point_value(point_value),
    .point_good(point_good),
    .point_last(point_last),
    .point_check(point_check),
    .begin_scan(begin_scan),
    .record_point(record_point),
    .stale(stale),
    .complete(complete),
    .fault(fault),
    .check_value(check_value),
    .duration(duration),
    .expected_index(expected_index),
    .launched(launched)
);

meter u_meter (
    .clk(clk),
    .rst(rst),
    .begin_scan(begin_scan),
    .record_point(record_point),
    .point_index(point_index),
    .point_good(point_good),
    .point_value(point_value),
    .good_count(good_count),
    .bad_count(bad_count),
    .total(total),
    .minimum(minimum),
    .maximum(maximum),
    .min_at(min_at),
    .max_at(max_at),
    .longest_gap(longest_gap),
    .peak_step(peak_step),
    .step_at(step_at),
    .coverage(coverage),
    .spread(spread),
    .variation(variation)
);

genvar c;
generate
for (c = 0; c < 4; c = c + 1) begin : clients
    ticket u_ticket (
        .clk(clk),
        .rst(rst),
        .admit(admit[c]),
        .cancel(cancel[c]),
        .cmd(cmd),
        .chosen(chosen[c]),
        .complete(complete),
        .release_slot(release_slot[c]),
        .flight(flight),
        .fault(fault),
        .good_count(good_count),
        .bad_count(bad_count),
        .total(total),
        .minimum(minimum),
        .maximum(maximum),
        .min_at(min_at),
        .max_at(max_at),
        .longest_gap(longest_gap),
        .peak_step(peak_step),
        .step_at(step_at),
        .coverage(coverage),
        .spread(spread),
        .variation(variation),
        .waiting(waiting[c]),
        .active(active[c]),
        .finished(finished[c]),
        .urgent(urgent[c]),
        .retried(retried[c]),
        .tags(tags[c*8 +: 8]),
        .tiles(tiles[c*8 +: 8]),
        .lengths(lengths[c*4 +: 4]),
        .ages(ages[c*8 +: 8]),
        .requeue(requeue[c]),
        .settled_ok(settled_ok[c]),
        .settled_bad(settled_bad[c]),
        .alarm_hit(alarm_hit[c]),
        .reports(reports[c*160 +: 160])
    );
end
endgenerate

delivery u_delivery (
    .clk(clk),
    .rst(rst),
    .finished(finished),
    .reports(reports),
    .out_ready(out_ready),
    .out_valid(out_valid),
    .out_client(out_client),
    .out_data(out_data),
    .out_first(out_first),
    .out_last(out_last),
    .release_slot(release_slot),
    .backed(backed),
    .delivered(delivered),
    .word_index(word_index)
);

ledger u_ledger (
    .clk(clk),
    .rst(rst),
    .clear_stats(clear_stats),
    .take_snapshot(take_snapshot),
    .page(page),
    .admit(admit),
    .cancel(cancel),
    .chosen(chosen),
    .requeue(requeue),
    .settled_ok(settled_ok),
    .settled_bad(settled_bad),
    .alarm_hit(alarm_hit),
    .waiting(waiting),
    .finished(finished),
    .expired(expired),
    .active(active),
    .issue(issue),
    .launched(launched),
    .complete(complete),
    .fault(fault),
    .stale(stale),
    .record_point(record_point),
    .point_good(point_good),
    .backed(backed),
    .delivered(delivered),
    .offer(offer),
    .busy(busy),
    .paused(paused),
    .cooling(cooling),
    .page_data(page_data)
);

journal u_journal (
    .clk(clk),
    .rst(rst),
    .clear_stats(clear_stats),
    .complete(complete),
    .flight(flight),
    .zone(zone),
    .last_index(last_index),
    .group_mask(group_mask),
    .fault(fault),
    .duration(duration),
    .good_count(good_count),
    .check_value(check_value),
    .requeue(requeue),
    .settled_bad(settled_bad),
    .alarm_hit(alarm_hit),
    .history_index(history_index),
    .history_data(history_data),
    .history_valid(history_valid),
    .history_size(history_size)
);

recovery u_recovery (
    .clk(clk),
    .rst(rst),
    .complete(complete),
    .fault(fault),
    .launched(launched),
    .clear_stats(clear_stats),
    .cooling(cooling),
    .probation(probation),
    .trip(trip),
    .remaining(remaining),
    .level(level),
    .streak(streak),
    .last_fault(last_fault),
    .recoveries(recoveries),
    .outages(outages)
);

notifier u_notifier (
    .clk(clk),
    .rst(rst),
    .trip(trip),
    .stale(stale),
    .backed(backed),
    .offer(offer),
    .launched(launched),
    .delivered(delivered),
    .complete(complete),
    .fault(fault),
    .alarm_hit(alarm_hit),
    .settled_bad(settled_bad),
    .requeue(requeue),
    .expired(expired),
    .finished(finished),
    .paused(paused),
    .busy(busy),
    .waiting(waiting),
    .write_mask(write_mask),
    .ack_events(ack_events),
    .cmd(cmd),
    .irq(irq),
    .pending(pending),
    .enables(enables),
    .block_age(block_age),
    .offer_age(offer_age),
    .blocked_limit(blocked_limit),
    .offer_limit(offer_limit)
);
endmodule
`default_nettype wire
