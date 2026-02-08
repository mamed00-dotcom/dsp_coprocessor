#include <iostream>
#include <string>
#include <sstream>
#include <fstream>
#include <vector>
#include <cstdint>
#include <iomanip>

typedef int16_t q15_t;

// ============================================================================
// Fixed-Point Utilities
// ============================================================================

// Saturate 64-bit signed to Q1.15 range [-32768, 32767]
q15_t sat_q15(int64_t v) {
    if (v > 32767LL)       return 32767;
    if (v < -32768LL)      return -32768;
    return (q15_t)v;
}

// ============================================================================
// FIR Golden Model (Q1.15 fixed-point)
// ============================================================================
class FIRGoldenModel {
public:
    static const int NUM_TAPS = 16;
    
    q15_t coeffs[NUM_TAPS];
    q15_t x[NUM_TAPS];  // shift register
    
    FIRGoldenModel() {
        for (int i = 0; i < NUM_TAPS; i++) {
            coeffs[i] = 0;
            x[i] = 0;
        }
    }
    
    // Set coefficient at index idx
    void set_coeff(int idx, q15_t value) {
        if (idx >= 0 && idx < NUM_TAPS) {
            coeffs[idx] = value;
        }
    }
    
    // Process one sample and return output
    q15_t process_sample(q15_t sample) {
        // Multiply-accumulate: y = in * h[0] + x[0] * h[1] + x[1] * h[2] + ...
        int64_t acc = (int64_t)sample * coeffs[0];
        
        for (int k = 1; k < NUM_TAPS; k++) {
            acc += (int64_t)x[k-1] * coeffs[k];
        }
        
        // Round and shift from Q2.30 back to Q1.15
        // Add 0.5 LSB (2^14 in Q2.30) before right shift by 15
        int64_t y_shifted = (acc + 16384LL) >> 15;
        q15_t output = sat_q15(y_shifted);
        
        // Shift registers: x[15] <- x[14] <- ... <- x[0] <- sample
        for (int i = NUM_TAPS - 1; i > 0; i--) {
            x[i] = x[i-1];
        }
        x[0] = sample;
        
        return output;
    }
};

// ============================================================================
// Helper: Convert hex string to q15_t
// ============================================================================
q15_t hex_to_q15(const std::string& hex_str) {
    uint16_t u = (uint16_t)std::stoi(hex_str, nullptr, 16);
    return (q15_t)(int16_t)u;
}

// ============================================================================
// Helper: Convert q15_t to hex string (4 chars)
// ============================================================================
std::string q15_to_hex(q15_t val) {
    std::ostringstream oss;
    oss << std::uppercase << std::setfill('0') << std::setw(4) << std::hex 
        << (uint16_t)(int16_t)val;
    return oss.str();
}

// ============================================================================
// Main: Generate stimulus files and compute golden outputs
// ============================================================================
int main(int argc, char* argv[]) {
    
    std::cout << "========================================" << std::endl;
    std::cout << "FIR Golden Model Generator" << std::endl;
    std::cout << "========================================" << std::endl;
    
    FIRGoldenModel fir;
    
    // ========================================================================
    // Define coefficients: simple test case
    // h[0] = 0.5 (in Q1.15: 0x4000)
    // h[1] = 0.25
    // h[2] = 0.125
    // ... (geometric decay)
    // ========================================================================
    std::cout << "\n[GEN] Generating test coefficients (geometric decay)..." << std::endl;
    
    std::vector<q15_t> coeff_list;
    
    // h[0] = 0.5 → 0x4000
    coeff_list.push_back(0x4000);
    
    // h[k] ≈ 0.5 / 2^k (as Q1.15 values)
    for (int k = 1; k < FIRGoldenModel::NUM_TAPS; k++) {
        // Each tap = previous / 2
        q15_t val = coeff_list[k-1] >> 1;
        coeff_list.push_back(val);
    }
    
    // Write coefficients to hex file
    std::ofstream coef_file("data/coeffs.hex");
    if (!coef_file) {
        std::cerr << "ERROR: Could not open data/coeffs.hex for writing" << std::endl;
        return 1;
    }
    
    for (int i = 0; i < FIRGoldenModel::NUM_TAPS; i++) {
        fir.set_coeff(i, coeff_list[i]);
        coef_file << q15_to_hex(coeff_list[i]) << "\n";
        std::cout << "  coeff[" << i << "] = " << q15_to_hex(coeff_list[i]) << std::endl;
    }
    coef_file.close();
    std::cout << "[GEN] Wrote " << FIRGoldenModel::NUM_TAPS << " coefficients to data/coeffs.hex" << std::endl;
    
    // ========================================================================
    // Generate input stimulus: impulse response
    // input[0] = 0.999... (0x7FFF in Q1.15)
    // input[1..255] = 0
    // This tests transient response
    // ========================================================================
    std::cout << "\n[GEN] Generating input stimulus (impulse response test)..." << std::endl;
    
    std::vector<q15_t> input_list;
    input_list.push_back(0x7FFF);  // ≈ 1.0 in Q1.15
    
    for (int i = 1; i < 256; i++) {
        input_list.push_back(0x0000);  // zeros
    }
    
    std::ofstream input_file("data/input.hex");
    if (!input_file) {
        std::cerr << "ERROR: Could not open data/input.hex for writing" << std::endl;
        return 1;
    }
    
    for (int i = 0; i < (int)input_list.size(); i++) {
        input_file << q15_to_hex(input_list[i]) << "\n";
    }
    input_file.close();
    std::cout << "[GEN] Wrote " << input_list.size() << " input samples to data/input.hex" << std::endl;
    
    // ========================================================================
    // Compute golden outputs
    // ========================================================================
    std::cout << "\n[GOLD] Processing samples through golden model..." << std::endl;
    
    std::vector<q15_t> output_list;
    for (int i = 0; i < (int)input_list.size(); i++) {
        q15_t y = fir.process_sample(input_list[i]);
        output_list.push_back(y);
        
        if (i < 20 || i == (int)input_list.size() - 1) {
            std::cout << "  sample[" << i << "]: in=" << q15_to_hex(input_list[i]) 
                      << " -> out=" << q15_to_hex(y) << std::endl;
        } else if (i == 20) {
            std::cout << "  ..." << std::endl;
        }
    }
    
    // Write golden outputs to file
    std::ofstream output_file("data/output_golden.hex");
    if (!output_file) {
        std::cerr << "ERROR: Could not open data/output_golden.hex for writing" << std::endl;
        return 1;
    }
    
    for (int i = 0; i < (int)output_list.size(); i++) {
        output_file << q15_to_hex(output_list[i]) << "\n";
    }
    output_file.close();
    std::cout << "[GOLD] Wrote " << output_list.size() << " golden outputs to data/output_golden.hex" << std::endl;
    
    std::cout << "\n========================================" << std::endl;
    std::cout << "✓ Stimulus generation complete!" << std::endl;
    std::cout << "========================================" << std::endl;
    
    return 0;
}