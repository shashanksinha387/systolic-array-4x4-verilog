# Creates a Vivado project for the 4x4 systolic array accelerator.
#
# GUI:   Vivado Tcl Console ->  cd <repo>; source vivado/create_project.tcl
# Batch: vivado -mode batch -source vivado/create_project.tcl
# Other FPGA part: vivado -mode batch -source vivado/create_project.tcl -tclargs xc7z020clg400-1
#
# The project is written to vivado/build/ (ignored by git).

set root [file normalize [file join [file dirname [info script]] ..]]

# Default part: Artix-7 35T (Basys 3). Any 7-series / UltraScale part works.
set part xc7a35tcpg236-1
if {[info exists argc] && $argc > 0} { set part [lindex $argv 0] }

create_project systolic_array_4x4 [file join $root vivado build] -part $part -force

# Design sources
add_files -norecurse [list \
    [file join $root rtl accelerator_top.v] \
    [file join $root rtl sys_arch.v] \
    [file join $root rtl pe.v] \
    [file join $root rtl buffer.v] \
    [file join $root rtl weight_buffer.v] \
    [file join $root rtl output_buffer.v] ]
set_property top accelerator_top [current_fileset]

# Simulation source
add_files -fileset sim_1 -norecurse [file join $root tb tb_accelerator_top.v]
set_property top tb_accelerator_top [get_filesets sim_1]
set_property top_lib xil_defaultlib [get_filesets sim_1]
# Run until the testbench calls $finish (default would stop at 1000 ns)
set_property -name {xsim.simulate.runtime} -value {all} -objects [get_filesets sim_1]

update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

puts "Project created: [file join $root vivado build systolic_array_4x4.xpr]"
puts "Next: Flow Navigator -> SIMULATION -> Run Simulation -> Run Behavioral Simulation"
