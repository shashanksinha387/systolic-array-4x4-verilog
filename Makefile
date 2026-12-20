# Simulate with Icarus Verilog
RTL = rtl/accelerator_top.v rtl/sys_arch.v rtl/pe.v rtl/buffer.v rtl/weight_buffer.v rtl/output_buffer.v
TB  = tb/tb_accelerator_top.v

.PHONY: sim wave clean

sim:            ## build and run the self-checking testbench
	iverilog -g2005 -Wall -o sim.out $(RTL) $(TB)
	vvp sim.out

wave:           ## same, and dump wave.vcd for GTKWave
	iverilog -g2005 -Wall -DDUMP -o sim.out $(RTL) $(TB)
	vvp sim.out
	@echo "Open with: gtkwave wave.vcd"

clean:
	rm -f sim.out wave.vcd
