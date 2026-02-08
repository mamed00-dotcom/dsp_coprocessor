#!/usr/bin/env tclsh
# verifyDSP.tcl - DSP Coprocessor Output Verification (Quartus/ModelSim Compatible)
# Usage: tclsh verify.tcl

proc hex_to_q15 {hex_str} {
    if {$hex_str eq ""} {
        return 0
    }
    set val [expr "0x$hex_str"]
    # Sign-extend 16-bit to signed
    if {$val & 0x8000} {
        set val [expr {$val - 0x10000}]
    }
    return $val
}

proc q15_to_hex {val} {
    set unsigned [expr {$val & 0xFFFF}]
    return [format "%04x" $unsigned]
}

puts "=========================================="
puts "DSP Coprocessor Output Verification"
puts "=========================================="

set fpga_file "data/output_fpga.hex"
set golden_file "data/output_golden.hex"

# Check files exist
if {![file exists $fpga_file]} {
    puts "\n✗ ERROR: $fpga_file not found"
    puts "   (Did simulation generate output?)"
    exit 1
}

if {![file exists $golden_file]} {
    puts "\n✗ ERROR: $golden_file not found"
    puts "   (Run gen_stimulus to generate golden model)"
    exit 1
}

# Load FPGA output
puts "\n\[LOAD\] Reading $fpga_file..."
set fd [open $fpga_file r]
set fpga_lines {}
while {[gets $fd line] >= 0} {
    set line [string trim $line]
    if {$line ne ""} {
        lappend fpga_lines $line
    }
}
close $fd

# Load golden output
puts "\[LOAD\] Reading $golden_file..."
set fd [open $golden_file r]
set golden_lines {}
while {[gets $fd line] >= 0} {
    set line [string trim $line]
    if {$line ne ""} {
        lappend golden_lines $line
    }
}
close $fd

# Convert to decimal for comparison
set fpga_samples {}
foreach line $fpga_lines {
    lappend fpga_samples [hex_to_q15 $line]
}

set golden_samples {}
foreach line $golden_lines {
    lappend golden_samples [hex_to_q15 $line]
}

puts "\n\[COMP\] FPGA samples:   [llength $fpga_samples]"
puts "\[COMP\] Golden samples: [llength $golden_samples]"

# Check length match
if {[llength $fpga_samples] != [llength $golden_samples]} {
    puts "\n✗ LENGTH MISMATCH: got [llength $fpga_samples], expected [llength $golden_samples]"
    exit 1
}

# Compare sample-by-sample
puts "\n\[COMP\] Comparing [llength $fpga_samples] samples..."

set mismatches {}
set idx 0
foreach fpga $fpga_samples golden $golden_samples {
    if {$fpga != $golden} {
        lappend mismatches [list $idx $fpga $golden]
    }
    incr idx
}

puts ""
if {[llength $mismatches] == 0} {
    puts "✓ PASS: All samples match golden model!"
    
    puts "\n\[SAMPLES\] First 5 outputs:"
    for {set i 0} {$i < 5 && $i < [llength $fpga_samples]} {incr i} {
        set val [lindex $fpga_samples $i]
        puts "  \[$i\] [q15_to_hex $val]"
    }
    
    if {[llength $fpga_samples] > 10} {
        puts "  ..."
        puts "\n\[SAMPLES\] Last 5 outputs:"
        for {set i [expr {[llength $fpga_samples] - 5}]} {$i < [llength $fpga_samples]} {incr i} {
            set val [lindex $fpga_samples $i]
            puts "  \[$i\] [q15_to_hex $val]"
        }
    }
    
    puts "\n\[RESULT\] [llength $fpga_samples] / [llength $fpga_samples] samples correct"
    puts "\n=========================================="
    exit 0
} else {
    puts "✗ FAIL: [llength $mismatches] sample(s) mismatch!"
    
    puts "\n\[MISMATCHES\] First 10 errors:"
    
    set count 0
    foreach mismatch [lrange $mismatches 0 9] {
        set idx [lindex $mismatch 0]
        set fpga [lindex $mismatch 1]
        set golden [lindex $mismatch 2]
        puts "  \[$idx\] FPGA=[q15_to_hex $fpga], Golden=[q15_to_hex $golden]"
        incr count
    }
    
    if {[llength $mismatches] > 10} {
        puts "  ... and [expr {[llength $mismatches] - 10}] more"
    }
    
    set passed [expr {[llength $fpga_samples] - [llength $mismatches]}]
    puts "\n\[RESULT\] $passed / [llength $fpga_samples] samples correct"
    puts "\n=========================================="
    exit 1
}
