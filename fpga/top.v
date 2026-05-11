// Tang Nano 9K board wrapper around the TinyTapeout user module.
// Maps the tt_um_* interface to physical pins so the same RTL in ../src
// can be flashed to a Gowin GW1NR-9C and exercised on real hardware in
// parallel with the ASIC flow.

`default_nettype none

module top (
    input  wire       clk_27,        // 27 MHz oscillator (pin 52)
    input  wire       rst_btn,       // S1 button, active-low (pin 4)

    input  wire [7:0] ui_in,         // RAM data in (program mode)
    output wire [7:0] uo_out,        // 7 segments + segment-select 1
    inout  wire [7:0] uio,           // bidirectional bus (addr / mode / write / sel2,3)

    output wire [5:0] led_n          // onboard LEDs, active-low; mirror uo_out[5:0]
);

    // -------------------------------------------------------------------
    // Clock divider
    //   The TinyTapeout design targets clock_hz = 1_000_000 (info.yaml).
    //   The board has a 27 MHz crystal, so we divide.
    //
    //   CLK_DIV_BITS=5  -> 27 MHz / 32  ~= 843 kHz   (close to design target)
    //   CLK_DIV_BITS=22 -> 27 MHz / 4M  ~= 6.4 Hz    (watchable on LEDs)
    //   CLK_DIV_BITS=0  -> pass-through 27 MHz       (only if your design closes timing)
    // -------------------------------------------------------------------
    parameter integer CLK_DIV_BITS = 5;

    reg [22:0] div_cnt;
    always @(posedge clk_27) div_cnt <= div_cnt + 1'b1;

    wire user_clk = (CLK_DIV_BITS == 0) ? clk_27 : div_cnt[CLK_DIV_BITS == 0 ? 0 : CLK_DIV_BITS - 1];

    // -------------------------------------------------------------------
    // Bidirectional uio bus
    //   The TT spec lets each uio bit be driven as input or output based
    //   on uio_oe[i]. We model that with per-bit tri-state at the pad.
    // -------------------------------------------------------------------
    wire [7:0] uio_in_int;
    wire [7:0] uio_out_int;
    wire [7:0] uio_oe_int;

    genvar gi;
    generate
        for (gi = 0; gi < 8; gi = gi + 1) begin : uio_buf
            assign uio[gi]        = uio_oe_int[gi] ? uio_out_int[gi] : 1'bz;
            assign uio_in_int[gi] = uio[gi];
        end
    endgenerate

    // Mirror low six segment outputs onto the onboard LEDs (active-low pads)
    assign led_n = ~uo_out[5:0];

    // -------------------------------------------------------------------
    // The TT user module. Its sources live in ../src and are reused
    // unchanged by the ASIC flow.
    // -------------------------------------------------------------------
    tt_um_libokuohai_asap_cpu_v2 dut (
        .ui_in   (ui_in),
        .uo_out  (uo_out),
        .uio_in  (uio_in_int),
        .uio_out (uio_out_int),
        .uio_oe  (uio_oe_int),
        .ena     (1'b1),
        .clk     (user_clk),
        .rst_n   (rst_btn)
    );

endmodule
