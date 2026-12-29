// dsp_top: digital half of the E-band trading link.
//
// The port list is frozen. The RF side and the chip assembly build against it,
// so change it only together with docs/interface.md, and only when both of us agree.

module dsp_top (
    // Single clean 62.5 MHz clock from the analog 1:8 deserializer (1.2 V domain)
    input  wire        clk_dsp,
    input  wire        rst_n,           // Active-low synchronous/async reset

    // Streaming 500 MBaud QPSK symbols demuxed 1:8 -> 16 bits every clock tick
    input  wire [7:0]  rx_i,            // 8 parallel In-Phase hard-sliced bits
    input  wire [7:0]  rx_q,            // 8 parallel Quadrature hard-sliced bits
    input  wire        rx_valid,        // 1 when radio front-end is active

    // Trading decision outputs (to chip output pads)
    output wire        spec_trigger,    // Fires at Cycle 1 (Cycle 0 in chirp mode)
    output wire        commit_ok,       // Fires at Cycle 3 if CRC-16 passes
    output wire        abort_cancel,    // Cycle 3 if CRC-16 fails after trigger; Cycle 1
                                        // in chirp mode if the header disagrees
    output wire [2:0]  trig_instr_id,   // Matched instrument ID
    output wire [7:0]  trig_price,      // Matched price delta (two's complement; a
                                        // `signed` port here breaks LibreLane's STA)

    // Slow SPI configuration bus (synchronize spi_sclk/cs_n/mosi into clk_dsp!)
    input  wire        spi_sclk,
    input  wire        spi_cs_n,
    input  wire        spi_mosi,
    output wire        spi_miso,

    // Static control knobs routed over to the RF front-end
    output wire [3:0]  rf_gain_ctrl,
    output wire [7:0]  rf_bias_trim,
    output wire        rf_loopback_en,

    // Raw debug / bypass port
    output wire [15:0] dbg_data,
    output wire        dbg_valid
);
    // Everything below joins the blocks and is complete. The work is inside them.

    // Reset: goes low at once, comes high in step with the clock.
    wire rst_sync_n;
    reset_sync u_reset_sync (
        .clk_dsp    (clk_dsp),
        .rst_n      (rst_n),
        .rst_sync_n (rst_sync_n)
    );

    // Pack 8 I bits and 8 Q bits into one 16-bit word. Bit 15 is the oldest.
    wire [15:0] rx_word = {rx_i[7], rx_q[7], rx_i[6], rx_q[6],
                           rx_i[5], rx_q[5], rx_i[4], rx_q[4],
                           rx_i[3], rx_q[3], rx_i[2], rx_q[2],
                           rx_i[1], rx_q[1], rx_i[0], rx_q[0]};

    // Settings from SPI
    wire [1:0]  cfg_mode;
    wire [2:0]  cfg_target_id;
    wire [7:0]  cfg_price_thresh;
    wire [15:0] cfg_preamble;
    wire        cfg_chirp;

    // Signals between blocks
    wire [15:0] pre_word, chirp_aligned, target_word, fixed_word;
    wire [1:0]  pre_idx, chirp_idx;
    wire        pre_found, chirp_found;
    wire        single_err, double_err, header_hit, pending_trigger;
    wire        header_trigger, chirp_fire, chirp_cancel, chirp_fired, crc_abort;
    wire [2:0]  header_id;
    wire [15:0] ts_start, ts_spec, ts_commit;

    // Chirp mode finds packets another way. Everything after this is shared.
    wire [15:0] aligned_word = cfg_chirp ? chirp_aligned : pre_word;
    wire [1:0]  word_idx     = cfg_chirp ? chirp_idx     : pre_idx;
    wire        sync_found   = cfg_chirp ? chirp_found   : pre_found;

    // Chirp mode fires on Word 0. The header can then only confirm or cancel.
    // A chirp too damaged to fire can still commit, late but checked by the CRC.
    // was_fired is saved at Word 2, so it cannot change while crc_abort does and
    // put a glitch on the pin.
    reg was_fired;
    always @(posedge clk_dsp or negedge rst_sync_n) begin
        if (!rst_sync_n)           was_fired <= 1'b0;
        else if (word_idx == 2'd2) was_fired <= chirp_fired;
    end
    assign spec_trigger  = cfg_chirp ? chirp_fire : header_trigger;
    assign abort_cancel  = cfg_chirp ? (chirp_cancel || (crc_abort && was_fired)) : crc_abort;
    assign trig_instr_id = cfg_chirp ? cfg_target_id : header_id;

    // Mode 2 replaces the header with the Hamming-corrected one. The trigger
    // and the CRC must both see the same version.
    wire        use_fixed = (cfg_mode == 2'b10) && (word_idx == 2'd1);
    wire [15:0] word      = use_fixed ? fixed_word : aligned_word;

    sync_aligner u_sync_aligner (
        .clk_dsp      (clk_dsp),
        .rst_n        (rst_sync_n),
        .rx_word      (rx_word),
        .rx_valid     (rx_valid),
        .cfg_preamble (cfg_preamble),
        .aligned_word (pre_word),
        .word_idx     (pre_idx),
        .sync_found   (pre_found)
    );

    chirp_sync u_chirp_sync (
        .clk_dsp      (clk_dsp),
        .rst_n        (rst_sync_n),
        .rx_word      (rx_word),
        .rx_valid     (rx_valid && cfg_chirp),
        .cfg_preamble (cfg_preamble),
        .aligned_word (chirp_aligned),
        .word_idx     (chirp_idx),
        .packet_start (chirp_found),
        .locked       ()
    );

    chirp_word u_chirp_word (
        .instr_id (cfg_target_id),
        .big      (1'b1),
        .word     (target_word)
    );

    chirp_trigger u_chirp_trigger (
        .clk_dsp      (clk_dsp),
        .rst_n        (rst_sync_n),
        .cfg_mode     (cfg_mode),
        .target_word  (target_word),
        .aligned_word (chirp_aligned),
        .packet_start (chirp_found),
        .word_idx     (chirp_idx),
        .header_hit   (header_hit),
        .fire         (chirp_fire),
        .cancel       (chirp_cancel),
        .fired        (chirp_fired)
    );

    hamming_dec u_hamming_dec (
        .word_in    (aligned_word),
        .word_out   (fixed_word),
        .single_err (single_err),
        .double_err (double_err)
    );

    trigger_engine u_trigger_engine (
        .clk_dsp          (clk_dsp),
        .rst_n            (rst_sync_n),
        .cfg_mode         (cfg_mode),
        .cfg_target_id    (cfg_target_id),
        .cfg_price_thresh (cfg_price_thresh),
        .word_idx         (word_idx),
        .header           (word),
        .double_err       (double_err),
        .hit              (header_hit),
        .spec_trigger     (header_trigger),
        .pending_trigger  (pending_trigger),
        .trig_instr_id    (header_id),
        .trig_price       (trig_price)
    );

    crc16_checker u_crc16_checker (
        .clk_dsp         (clk_dsp),
        .rst_n           (rst_sync_n),
        .cfg_mode        (cfg_mode),
        .word_idx        (word_idx),
        .word            (word),
        .pending_trigger (pending_trigger),
        .commit_ok       (commit_ok),
        .abort_cancel    (crc_abort)
    );

    latency_timer u_latency_timer (
        .clk_dsp      (clk_dsp),
        .rst_n        (rst_sync_n),
        .sync_found   (sync_found),
        .spec_trigger (spec_trigger),
        .commit_ok    (commit_ok),
        .ts_start     (ts_start),
        .ts_spec      (ts_spec),
        .ts_commit    (ts_commit)
    );

    spi_regfile u_spi_regfile (
        .clk_dsp          (clk_dsp),
        .rst_n            (rst_sync_n),
        .spi_sclk         (spi_sclk),
        .spi_cs_n         (spi_cs_n),
        .spi_mosi         (spi_mosi),
        .spi_miso         (spi_miso),
        .cfg_mode         (cfg_mode),
        .cfg_chirp        (cfg_chirp),
        .cfg_target_id    (cfg_target_id),
        .cfg_price_thresh (cfg_price_thresh),
        .cfg_preamble     (cfg_preamble),
        .rf_gain_ctrl     (rf_gain_ctrl),
        .rf_bias_trim     (rf_bias_trim),
        .rf_loopback_en   (rf_loopback_en),
        .inc_packets      (sync_found),
        .inc_triggers     (spec_trigger),
        .inc_aborts       (abort_cancel),
        .inc_fixes        (use_fixed && single_err),
        .ts_start         (ts_start),
        .ts_spec          (ts_spec),
        .ts_commit        (ts_commit)
    );

    debug_mux u_debug_mux (
        .cfg_mode  (cfg_mode),
        .rx_word   (rx_word),
        .rx_valid  (rx_valid),
        .dbg_data  (dbg_data),
        .dbg_valid (dbg_valid)
    );
endmodule
