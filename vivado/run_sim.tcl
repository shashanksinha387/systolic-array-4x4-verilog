# One command: build the project and run the self-checking testbench in xsim.
#
#   vivado -mode batch -source vivado/run_sim.tcl
#
# Look for "ALL TESTS PASSED: 54 tests, 864 element checks" in the output.

source [file join [file dirname [info script]] create_project.tcl]
launch_simulation -simset sim_1 -mode behavioral
close_sim
