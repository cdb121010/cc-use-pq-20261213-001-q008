`timescale 1ns/1ps
`default_nettype none
module bench;
reg clk;
reg rst;
reg cmd_valid;
wire cmd_ready;
reg [63:0] cmd;
wire ack_valid;
reg ack_ready;
wire [63:0] ack;
wire offer;
reg probe_ready;
wire [7:0] flight;
wire [7:0] zone;
wire [3:0] last_index;
reg point_valid;
wire point_ready;
reg [7:0] point_id;
reg [3:0] point_index;
reg [11:0] point_value;
reg point_good;
reg point_last;
reg [7:0] point_check;
wire out_valid;
reg out_ready;
wire [1:0] out_client;
wire out_first;
wire out_last;
wire [31:0] out_data;
wire irq;
sweep_hub dut (
    .clk(clk),
    .rst(rst),
    .cmd_valid(cmd_valid),
    .cmd_ready(cmd_ready),
    .cmd(cmd),
    .ack_valid(ack_valid),
    .ack_ready(ack_ready),
    .ack(ack),
    .offer(offer),
    .probe_ready(probe_ready),
    .flight(flight),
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
    .out_valid(out_valid),
    .out_ready(out_ready),
    .out_client(out_client),
    .out_first(out_first),
    .out_last(out_last),
    .out_data(out_data),
    .irq(irq)
);

integer cycle;
integer checks;
integer sent;
integer returned;
integer reports;
integer seed;
integer extra;
integer chosen_test;
integer tweak;
integer n;
integer m;
reg [7:0] crc;
reg [63:0] response;
reg [159:0] packet;
reg [159:0] collected;
reg [159:0] inbox [0:3];
reg [3:0] seen;
reg [1:0] owner;
integer word_no;
reg held;
reg [35:0] hold_data;
reg blocked;
reg [19:0] held_offer;
reg waiting_ack;
reg [63:0] held_ack;
reg [7:0] current;

always #5 clk = !clk;
task automatic verify(input logic truth, input string what);
    begin
        checks = checks + 1;
        if (truth !== 1'b1)
            $fatal(1,"cycle %0d: %s",cycle,what);
    end
endtask

always @(posedge clk) begin
    cycle = cycle + 1;
    if (cycle > 110000)
        $fatal(1,"simulation timeout");
    if (rst) begin
        held = 0;
        blocked = 0;
        waiting_ack = 0;
        sent = 0;
        returned = 0;
        reports = 0;
        word_no = 0;
        seen = 0;
        collected = 0;
    end else begin
        if (held)
            verify(out_valid && hold_data === {out_client,out_first,out_last,out_data},
                   "packet changed under stall");
        if (blocked)
            verify(offer && held_offer === {flight,zone,last_index},
                   "probe request changed");
        if (waiting_ack)
            verify(ack_valid && ack === held_ack,"reply changed");
        held = out_valid && !out_ready;
        blocked = offer && !probe_ready;
        waiting_ack = ack_valid && !ack_ready;
        hold_data = {out_client,out_first,out_last,out_data};
        held_offer = {flight,zone,last_index};
        held_ack = ack;
        if (cmd_valid && cmd_ready)
            sent = sent + 1;
        if (ack_valid && ack_ready)
            returned = returned + 1;
        verify(returned <= sent && sent - returned <= 1,"reply conservation");
        verify(!(offer && point_ready),"probe cannot receive before launch");
        verify(!(dut.waiting & dut.active),"queued and active");
        verify(!(dut.finished & (dut.waiting | dut.active)),"finished still in use");
        if (offer && probe_ready)
            $display("SCAN cycle=%0d id=%0d tile=%0d count=%0d group=%b",
                cycle,flight,zone,last_index+1,dut.group_mask);
        if (dut.complete)
            $display("SEAL cycle=%0d id=%0d fault=%0d good=%0d sum=%0d mask=%h again=%b",
                cycle,flight,dut.fault,dut.good_count,dut.total,dut.coverage,dut.requeue);
        if (out_valid && out_ready) begin
            verify(out_first == (word_no == 0),"header boundary");
            verify(out_last == (word_no == 4),"tail boundary");
            if (word_no == 0)
                owner = out_client;
            verify(out_client == owner,"interleaved clients");
            collected[word_no*32 +: 32] = out_data;
            if (out_last) begin
                reports = reports + 1;
                inbox[owner] = collected;
                seen[owner] = 1;
                word_no = 0;
                $display("REPORT cycle=%0d client=%0d tag=%0d result=%0d alert=%b retry=%b payload=%h",
                    cycle,owner,collected[7:0],collected[26:24],collected[28],collected[27],collected);
            end else begin
                word_no = word_no + 1;
            end
        end
    end
end

task automatic step;
    begin
        @(negedge clk);
    end
endtask

task automatic reset_board;
    begin
        rst = 1;
        cmd_valid = 0;
        cmd = 0;
        ack_ready = 1;
        point_valid = 0;
        point_good = 0;
        point_index = 0;
        point_last = 0;
        point_id = 0;
        point_value = 0;
        point_check = 0;
        probe_ready = 0;
        out_ready = 0;
        repeat (2) step;
        verify(!out_valid && !point_ready && !offer && !ack_valid,"synchronous reset");
        verify(!irq && !cmd_ready,"reset masks commands");
        rst = 0;
        step;
        verify(cmd_ready && flight == 0,"restart clean");
    end
endtask

function automatic [63:0] book(
    input [1:0] who, input [7:0] tag_id, input [7:0] tile,
    input [4:0] size, input [4:0] needed, input [11:0] threshold,
    input [11:0] span, input retry_flag, input fast);
    reg [3:0] last;
    begin
        last = size - 1;
        book = {4'h1,who,tag_id,tile,last,needed,threshold,span,retry_flag,fast,7'b0};
    end
endfunction

task automatic issue_cmd(input [63:0] value, input [3:0] status);
    begin
        cmd_valid = 1;
        cmd = value;
        while (!cmd_ready) step;
        step;
        cmd_valid = 0;
        verify(ack_valid,"acknowledgement missing");
        response = ack;
        verify(ack[63:60] == value[63:60],"opcode mismatch");
        verify(ack[59:56] == status,"unexpected command status");
    end
endtask

task automatic launch(input [7:0] tile, input integer size, input [3:0] mask);
    begin
        while (!offer) step;
        verify(zone == tile,"wrong route");
        verify(last_index == size - 1,"wrong extent");
        verify(dut.group_mask == mask,"wrong coalescing");
        current = flight;
        crc = 0;
        probe_ready = 1;
        step;
        probe_ready = 0;
        verify(point_ready,"first transfer window");
    end
endtask

// Long division checks the streaming CRC with a different formulation.
function automatic [7:0] reference_crc(input [7:0] old, input [16:0] fields);
    reg [24:0] bits;
    integer j;
    begin
        bits = {old,17'b0} ^ {fields,8'd0};
        for (j = 24; j >= 8; j = j - 1)
            if (bits[j])
                bits = bits ^ (25'h107 << (j-8));
        reference_crc = bits[7:0];
    end
endfunction

task automatic point(input [3:0] idx, input [11:0] amount,
                     input good, input last, input corrupt);
    begin
        verify(point_ready,"receiver unavailable");
        point_valid = 1;
        point_id = current;
        point_index = idx;
        point_good = good;
        point_last = last;
        point_value = amount;
        crc = reference_crc(crc,{idx,good,amount});
        point_check = crc ^ corrupt;
        step;
        point_valid = 0;
    end
endtask

task automatic drain(input integer count);
    begin
        out_ready = 1;
        while (reports < count) step;
        out_ready = 0;
        verify(reports == count,"report count");
    end
endtask

task automatic get_page(input [2:0] index);
    begin
        issue_cmd({4'h6,57'd0,index},0);
        $display("PAGE index=%0d stamp=%0d high=%0d mid=%0d low=%0d",
            index,response[55:48],response[47:32],response[31:16],response[15:0]);
    end
endtask

task automatic history(input [2:0] index);
    begin
        issue_cmd({4'h8,57'd0,index},0);
        $display("HISTORY age=%0d id=%0d zone=%0d group=%b fault=%0d elapsed=%0d",
            index,response[7:0],response[15:8],response[23:20],
            response[26:24],response[39:32]);
    end
endtask

task automatic common_trip(input integer variant);
    begin
        reset_board;
        issue_cmd(book(0,40,21,4,2,100,4095,0,0),0);
        issue_cmd(book(1,41,21,4,4,300,120,1,0),0);
        launch(21,4,3);
        point(0,50,1,0,0);
        point(1,110,1,0,0);
        point(2,400,variant == 0,0,0);
        point(3,130,1,1,0);
        step;
        verify(dut.finished == 1 && dut.waiting == 2,"split retry");
        repeat (5) step;
        verify(out_valid && out_first,"first report held");
        launch(21,4,2);
        point(0,220,1,0,0);
        point(1,250,1,0,0);
        point(2,290,1,0,0);
        point(3,300,1,1,0);
        drain(2);
        verify(seen == 3,"subscribers");
        verify(inbox[0][63:48] == (variant ? 290 : 690),"first sum");
        verify(inbox[0][28] && !inbox[0][27],"first alert");
        verify(inbox[1][28:27] == 3,"inclusive alert on retry");
        verify(inbox[1][63:48] == 1060,"second sum");
        verify(inbox[1][23:16] == 2,"second flight");
        verify(inbox[0][23:16] == 1,"retained flight");
        verify(inbox[0][111:96] == (variant ? 11 : 15),"gap coverage");
        verify(inbox[0][143:128] == (variant ? 60 : 620),"variation");
        issue_cmd(64'h5000000000000000,0);
        get_page(1);
        verify(response[47:0] == {16'd1,16'd1,16'd2},"trip accounting");
        get_page(2);
        verify(response[47:0] == {16'd2,16'd0,16'd2},"ticket accounting");
        history(1);
        verify(response[43:40] == 2,"archived retry");
    end
endtask

task automatic windows(input integer variant);
    begin
        reset_board;
        issue_cmd(book(0,5,3,4,2,200,300,0,0),0);
        issue_cmd(book(1,6,3,variant ? 3 : 4,2,100,500,0,0),0);
        launch(3,4,variant ? 1 : 3);
        point(0,500,1,0,0);
        point(1,210,1,0,0);
        point(2,0,0,0,0);
        point(3,200,1,1,0);
        if (variant) begin
            launch(3,3,2);
            point(0,500,1,0,0);
            point(1,210,1,0,0);
            point(2,0,0,1,0);
        end
        drain(2);
        verify(inbox[1][63:48] == (variant ? 710 : 910),"window sum");
        verify(inbox[0][26:24] == 0,"exact spread allowed");
        verify(inbox[0][46:42] == 1,"invalid run");
        verify(inbox[0][127:124] == 1,"peak position");
        verify(inbox[0][91:88] == 3,"minimum position");
        verify(flight == 1 + variant,"physical requests");
    end
endtask

task automatic extremes(input integer variant);
    begin
        reset_board;
        issue_cmd(book(2,9,42,4,4,4095,200,0,0),0);
        launch(42,4,4);
        point(0,3895,1,0,0);
        point(1,4095,1,0,0);
        point(2,4095,1,0,0);
        point(3,3895-variant,1,1,0);
        drain(1);
        verify(inbox[2][26:24] == (variant ? 6 : 0),"spread boundary");
        verify(inbox[2][28] == !variant,"alert gating");
        verify(inbox[2][30],"retain quality evidence");
        verify(inbox[2][95:92] == 1,"first maximum wins");
        verify(inbox[2][91:88] == (variant ? 3 : 0),"last sample matters");
        verify(inbox[2][123:112] == 200+variant,"jump size");
    end
endtask

task automatic priority_case(input integer variant);
    begin
        reset_board;
        issue_cmd(book(2,18,1,2,2,100,500,0,1),0);
        launch(1,2,4);
        point(0,30,1,0,0);
        issue_cmd(book(3,19,2,1,1,50,500,0,0),0);
        issue_cmd(book(0,20,3,1,1,50,500,0,1),0);
        if (variant)
            issue_cmd(book(1,21,4,1,1,50,500,0,1),0);
        repeat (3) step;
        verify(!offer,"current scan is exclusive");
        point(1,40,1,1,0);
        launch(3,1,1);
        point(0,45,1,1,0);
        if (variant) begin
            launch(4,1,2);
            point(0,55,1,1,0);
        end
        launch(2,1,8);
        point(0,60,1,1,0);
        drain(3+variant);
        verify(inbox[2][63:48] == 70,"head task intact");
        verify(inbox[3][23:16] == 3+variant,"ordinary scan delayed");
        verify(inbox[0][23:16] == 2,"urgent selection");
    end
endtask
task automatic link_case(input integer variant);
    begin
        reset_board;
        issue_cmd(book(0,30,9,2,1,70,90,0,1),0);
        launch(9,2,1);
        point(0,60,1,0,0);
        point(1,80,1,1,variant);
        drain(1);
        verify(inbox[0][26:24] == (variant ? 3 : 0),"checksum decision");
        verify(inbox[0][30] == !variant,"damaged stats hidden");
        verify(inbox[0][63:48] == (variant ? 0 : 140),"sealed sum");
        history(0);
        verify(response[26:24] == (variant ? 3 : 0),"stored fault");
        verify(response[31:27] == 2,"physical evidence");
    end
endtask

task automatic pause_case(input integer variant);
    begin
        reset_board;
        issue_cmd(book(1,44,10,1,1,1,0,1,1),0);
        launch(10,1,2);
        point(0,36,1,1,variant);
        issue_cmd(64'h4000000000000001,0);
        issue_cmd(book(2,45,10,1,1,30,0,0,1),3);
        if (variant) begin
            launch(10,1,2);
            point(0,25,1,1,0);
        end
        while (!out_valid) step;
        issue_cmd(64'h5000000000000000,0);
        get_page(0);
        verify(response[47:32] == 0,"not yet delivered");
        issue_cmd(64'h7000000000000000,6);
        drain(1);
        get_page(0);
        verify(response[47:32] == 0,"snapshot stable across delivery");
        issue_cmd(64'h5000000000000000,0);
        get_page(0);
        verify(response[47:32] == 1,"delivered accounted");
        get_page(1);
        verify(response[47:32] == variant,"pause retains retries");
        issue_cmd(64'h7000000000000000,0);
        issue_cmd(64'h8000000000000000,7);
        get_page(0);
        verify(response[55:0] == 0,"clear resets frozen pages");
        issue_cmd(64'h4000000000000000,0);
        issue_cmd(book(2,45,10,1,1,30,0,0,1),0);
    end
endtask

task automatic packet_case(input integer variant);
    begin
        reset_board;
        issue_cmd(book(3,54,10,1,1,200,0,0,1),0);
        launch(10,1,8);
        point(0,200,1,1,0);
        while (!out_valid) step;
        out_ready = 1;
        repeat (variant ? 4 : 1) step;
        out_ready = 0;
        verify(out_last == variant,"stalled word boundary");
        issue_cmd(book(3,55,11,1,1,200,0,0,1),2);
        issue_cmd(book(0,56,12,1,1,200,0,0,1),0);
        launch(12,1,1);
        point(0,199,1,1,0);
        repeat (6) step;
        verify(dut.finished == 9,"two pending clients");
        $display("BLOCK client=%0d word=%0d data=%h pending=%b",
            out_client,dut.word_index,out_data,dut.finished);
        drain(2);
        verify(inbox[3][7:0] == 54,"stalled payload retained");
        verify(!inbox[0][28],"below alert");
        issue_cmd(book(3,55,11,1,1,200,0,0,1),0);
        launch(11,1,8);
        point(0,201,1,1,0);
        drain(3);
        verify(inbox[3][7:0] == 55,"client reused");
    end
endtask

task automatic arrival_case(input integer variant);
    begin
        reset_board;
        issue_cmd(book(0,10,58,1,1,0,0,0,0),0);
        repeat (variant ? 4 : 2) step;
        issue_cmd(book(1,11,58,1,1,0,0,0,0),0);
        launch(58,1,variant ? 1 : 3);
        point(0,30,1,1,0);
        if (variant) begin
            launch(58,1,2);
            point(0,40,1,1,0);
        end
        drain(2);
        verify(inbox[1][63:48] == (variant ? 40 : 30),"admission edge");
        verify(inbox[0][151:144] == 3,"gather time");
    end
endtask

task automatic order_case(input integer variant);
    begin
        reset_board;
        issue_cmd(book(2,15,66,3,2,50,100,0,1),0);
        launch(66,3,4);
        point(0,20,1,0,0);
        if (variant)
            point(2,10,1,1,0);
        else begin
            point(1,40,0,0,0);
            point(2,10,1,1,0);
        end
        drain(1);
        verify(inbox[2][26:24] == variant,"missing position vs bad reading");
        verify(inbox[2][111:96] == (variant ? 0 : 5),"coverage");
        verify(inbox[2][143:128] == 0,"gap breaks adjacency");
    end
endtask

task automatic special_controls;
    reg [63:0] value;
    begin
        reset_board;
        issue_cmd(64'hf000000000000000,1);
        issue_cmd(64'h3000000000000101,1);
        issue_cmd(64'h3000000000030308,1);
        issue_cmd(64'h3000000000050a08,0);
        issue_cmd(book(1,3,8,16,17,0,0,0,0),1);
        issue_cmd(book(1,3,8,16,0,0,0,0,0),1);
        issue_cmd(book(1,3,8,16,1,0,0,0,0) | 1,1);
        issue_cmd(book(1,3,8,16,1,0,0,0,0),0);
        issue_cmd(book(1,4,8,16,1,0,0,0,0),2);
        verify(response[9:2] == 3,"existing tag returned");
        issue_cmd({4'h2,2'd1,8'd4,50'd0},5);
        issue_cmd(64'h3000000000050a08,6);
        issue_cmd(64'h9400000000000000,0);
        verify(response[13:6] == 3,"lookup tag");
        step;
        issue_cmd({4'h2,2'd1,8'd3,50'd0},0);
        verify(!offer,"cancel wins on selection edge");
        issue_cmd({4'h2,2'd1,8'd3,50'd0},4);
        issue_cmd(64'h0000000000000000,0);
        verify(response[15] && !response[12],"board drained");
        ack_ready = 0;
        value = ack;
        cmd_valid = 1;
        cmd = book(0,9,37,1,1,0,0,0,1);
        repeat (4) step;
        verify(!offer && !cmd_ready && ack == value,"command stall");
        ack_ready = 1;
        step;
        cmd_valid = 0;
        verify(ack_valid && ack[63:56] == 8'h10,"consume and replace");
        repeat (6) step;
        issue_cmd({4'h2,2'd0,8'd9,50'd0},4);
        launch(37,1,1);
        reset_board;
        verify(!point_ready,"reset aborts active scan");
        issue_cmd(book(2,44,55,1,1,1,0,0,1),0);
        launch(55,1,4);
        point(0,1,1,1,0);
        while (!out_valid) step;
        reset_board;
        verify(!out_valid && dut.finished == 0,"reset releases packet");
    end
endtask

task automatic stale_and_rest;
    integer left;
    begin
        reset_board;
        issue_cmd(64'h3000000000001004,0);
        issue_cmd(book(0,1,7,2,1,10,4095,1,1),0);
        launch(7,2,1);
        point(0,10,1,1,0);
        launch(7,2,1);
        point_id = current - 1;
        point_valid = 1;
        repeat (4) step;
        point_valid = 0;
        verify(!point_ready && dut.fault == 4,"stale cannot restart timer");
        step;
        verify(dut.cooling && dut.remaining == 8,"two failures");
        issue_cmd(book(1,2,8,1,1,5,10,0,1),0);
        for (left = 7; left > 0; left = left - 1) begin
            verify(!offer && dut.remaining == left,"quiet interval");
            step;
        end
        verify(dut.probation,"probation opens");
        launch(8,1,2);
        point(0,9,1,1,1);
        step;
        verify(dut.cooling && dut.remaining == 16,"longer quiet interval");
        drain(2);
        verify(inbox[0][26:24] == 4 && inbox[0][27],"retry exhausted");
        issue_cmd(64'ha000000000000000,0);
        verify(response[39:32] == 2,"two outages");
        issue_cmd(book(3,9,9,1,1,10,0,0,1),0);
        launch(9,1,8);
        repeat (3) step;
        point(0,12,0,1,0);
        drain(3);
        verify(inbox[3][26:24] == 5,"sparse but timely");
        verify(inbox[3][46:42] == 1,"empty good window");
        issue_cmd(64'ha000000000000000,0);
        verify(response[31:24] == 1,"quality failure proves transport");
        verify(response[20:0] == 0,"no longer isolated");
        issue_cmd(64'h5000000000000000,0);
        get_page(3);
        verify(response[47:32] == 4,"stale counter");
        get_page(4);
        verify(response[47:0] == {16'd1,16'd1,16'd1},"error classes");
    end
endtask
task automatic notices;
    begin
        reset_board;
        issue_cmd(64'hb000000000000000,1);
        issue_cmd(64'hb000000000202301,0);
        issue_cmd(book(0,1,2,1,1,7,0,0,1),0);
        while (!offer) step;
        repeat (2) step;
        verify(irq && dut.pending[9],"probe blocked");
        issue_cmd(64'hc000000000000200,0);
        repeat (2) step;
        verify(!irq,"clear during same stall");
        launch(2,1,1);
        point(0,7,1,1,0);
        issue_cmd(64'hc000000000000001,0);
        verify(irq && dut.pending[0],"new alarm wins clear");
        while (!out_valid) step;
        issue_cmd(64'hc000000000000001,0);
        verify(!irq,"first stalled cycle");
        step;
        verify(irq && dut.pending[8],"second stalled cycle");
        drain(1);
        issue_cmd(64'hd000000000000000,0);
        verify(response[11:8] == 4'b1101,"sticky events");
        issue_cmd(64'hc000000000000fff,0);
        verify(!irq,"ack all");
    end
endtask

task automatic fairness;
    begin
        reset_board;
        issue_cmd(64'h3000000000010410,0);
        issue_cmd(book(0,8,7,1,1,1,0,0,1),0);
        launch(7,1,1);
        issue_cmd(book(2,9,8,1,1,1,0,0,0),0);
        repeat (4) step;
        issue_cmd(book(1,10,9,1,1,1,0,0,1),0);
        point(0,7,1,1,0);
        launch(8,1,4);
        point(0,8,1,1,0);
        launch(9,1,2);
        point(0,9,1,1,0);
        drain(3);
        verify(inbox[2][151:144] >= 4,"aged client selected first");
        issue_cmd(64'h5000000000000000,0);
        get_page(6);
        verify(response[15:0] != 0,"age-priority charge");
    end
endtask

task automatic sweep_random;
    integer round;
    integer i;
    integer v;
    integer valid;
    integer expected_sum;
    integer valid_count;
    integer hi;
    integer lo;
    integer length;
    integer vector_mask;
    integer expected_delta;
    integer last_value;
    integer prior_good;
    integer run;
    integer longest;
    begin
        reset_board;
        seed = 531;
        for (round = 0; round < 28; round = round + 1) begin
            length = 16 - (round % 16);
            issue_cmd(book(round%4,round,5,length,1,2048,4095,0,1),0);
            launch(5,length,1 << (round%4));
            valid_count = 0;
            expected_sum = 0;
            expected_delta = 0;
            hi = 0;
            lo = 4095;
            prior_good = 0;
            run = 0;
            longest = 0;
            vector_mask = 0;
            for (i = 0; i < length; i = i + 1) begin
                v = round == 0 ? 4095 : ($random(seed) & 4095);
                valid = round == 0 || ($random(seed) & 3) != 0;
                if (valid) begin
                    vector_mask = vector_mask | (1 << i);
                    valid_count = valid_count + 1;
                    expected_sum = expected_sum + v;
                    if (hi < v) hi = v;
                    if (lo > v) lo = v;
                    if (prior_good)
                        expected_delta = expected_delta +
                            (v > last_value ? v-last_value : last_value-v);
                    run = 0;
                end else begin
                    run = run + 1;
                    if (run > longest) longest = run;
                end
                prior_good = valid;
                last_value = v;
                repeat ($random(seed) & 3) step;
                point(i,v,valid,i == length-1,0);
            end
            drain(round+1);
            packet = inbox[round%4];
            verify(packet[7:0] == round,"matching tag");
            verify(packet[36:32] == valid_count,"valid tally");
            verify(packet[41:37] == length-valid_count,"bad tally");
            verify(packet[46:42] == longest,"longest run");
            verify(packet[63:48] == expected_sum,"full-width sum");
            verify(packet[75:64] == (valid_count ? lo : 0),"minimum");
            verify(packet[87:76] == hi,"maximum");
            verify(packet[111:96] == vector_mask,"physical positions");
            verify(packet[143:128] == expected_delta,"no gap bridging");
        end
        for (i = 0; i < 8; i = i + 1) begin
            history(i);
            verify(response[7:0] == 28-i,"recent ring order");
        end
        repeat (65536) step;
        issue_cmd(64'h5000000000000000,0);
        get_page(7);
        verify(response[15:0] == 65535,"clock saturation");
    end
endtask

task automatic exercise(input integer which, input integer variant);
    begin
        $display("BEGIN stimulus=%0d variant=%0d",which,variant);
        case (which)
            1: windows(variant);
            2: extremes(variant);
            3: priority_case(variant);
            4: link_case(variant);
            5: pause_case(variant);
            6: packet_case(variant);
            7: arrival_case(variant);
            8: common_trip(variant);
            9: order_case(variant);
            default: $fatal(1,"unknown stimulus");
        endcase
    end
endtask

initial begin
    checks = 0;
    cycle = 0;
    clk = 0;
    rst = 1;
    chosen_test = 8;
    tweak = 0;
    extra = $value$plusargs("case=%d",chosen_test);
    extra = $value$plusargs("alt=%d",tweak);
    if ($test$plusargs("TRACE")) begin
        $dumpfile("survey.vcd");
        $dumpvars(1,bench);
    end
    if ($test$plusargs("ALL")) begin
        for (n = 1; n <= 9; n = n + 1)
            for (m = 0; m < 2; m = m + 1)
                exercise(n,m);
        special_controls;
        stale_and_rest;
        notices;
        fairness;
        sweep_random;
    end else begin
        exercise(chosen_test,tweak);
    end
    $display("PASS cycles=%0d checks=%0d",cycle,checks);
    $finish;
end
endmodule
`default_nettype wire
