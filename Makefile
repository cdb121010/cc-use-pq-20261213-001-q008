SHELL := /bin/sh
RTL := sweep_hub.v $(sort $(wildcard desk/*.v dispatch/*.v probe/*.v report/*.v))
RUN ?= /tmp/sweep-run
ARGS ?=
.PHONY: test synth demo waveform

$(RUN):
	mkdir -p "$@"

test: | $(RUN)
	iverilog -g2012 -Wall -Wno-timescale -s bench -o "$(RUN)/hub.vvp" $(RTL) tests/bench.v
	cd "$(RUN)" && vvp hub.vvp +ALL $(ARGS)

demo: | $(RUN)
	iverilog -g2012 -Wall -Wno-timescale -s bench -o "$(RUN)/demo.vvp" $(RTL) tests/bench.v
	cd "$(RUN)" && vvp demo.vvp +TRACE $(ARGS)
	$(MAKE) waveform RUN="$(RUN)"

waveform:
	awk -f tests/check.awk "$(RUN)/survey.vcd"

synth: | $(RUN)
	yosys -Q -q -l "$(RUN)/mapping.log" -p 'read_verilog $(RTL); hierarchy -check -top sweep_hub; proc; check -assert; select -assert-none t:$$dlatch t:$$adlatch; synth -top sweep_hub -flatten -noabc; abc -lut 4; check -assert; select -assert-none t:$$_DLATCH*; stat; write_json $(RUN)/hub.json'
	tail -n 34 "$(RUN)/mapping.log"
