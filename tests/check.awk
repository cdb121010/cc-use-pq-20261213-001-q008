# Icarus clock period is 10 ns, first rising edge at 5 ns.
# Sample the settled half-cycle immediately before each rising edge.
function reject(msg) {
    print "VCD error at", time, msg
    bad = 1
    exit 1
}
function sample(    word) {
    if (s["rst"] == "1") {
        pending = 0
        locked = 0
        offset = 0
        return
    }
    if (s["clk"] != "0") reject("clock phase")
    if (s["offer"] == "1" && s["probe_ready"] == "1") launches++
    if (s["point_valid"] == "1" && s["point_ready"] == "1") points++
    if (s["cmd_valid"] == "1" && s["cmd_ready"] == "1") pending++
    if (s["ack_valid"] == "1" && s["ack_ready"] == "1") pending--
    if (pending < 0 || pending > 1) reject("command response balance")
    word = s["out_client"] ":" s["out_first"] ":" s["out_last"] ":" s["out_data"]
    if (locked && (s["out_valid"] != "1" || word != kept)) reject("unstable output")
    locked = 0
    if (s["out_valid"] != "1") return
    if (word ~ /[xz]/) reject("unknown payload")
    if (s["out_ready"] != "1") {
        locked = 1
        kept = word
        holds++
        return
    }
    if (offset == 0) client = s["out_client"]
    if (client != s["out_client"]) reject("client switch")
    if ((offset == 0) != (s["out_first"] == "1")) reject("first")
    if ((offset == 4) != (s["out_last"] == "1")) reject("last")
    offset = (offset + 1) % 5
    if (offset == 0) packets++
}
$1 == "$var" { name[$4] = $5; next }
/^#/ {
    time = substr($0,2) + 0
    if (time % 10000 == 5000) sample()
    next
}
/^[01zx]/ { s[name[substr($0,2)]] = substr($0,1,1); next }
/^b/ { s[name[$2]] = substr($1,2); next }
END {
    if (bad || launches < 1 || packets < 1 || offset != 0 || points < 1) exit 1
    printf "WAVE scans=%d samples=%d packets=%d blocked_cycles=%d\n", launches,points,packets,holds
}
