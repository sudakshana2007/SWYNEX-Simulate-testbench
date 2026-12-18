module tb_logic_ctrl;
    reg clk = 0, reset = 0, enable = 0, a = 0, b = 0;
    wire q_comb, q_reg;
    integer fails = 0, checks = 0, rows = 0;
    integer fin, fout, n, r, id;
    integer v_reset, v_enable, v_a, v_b, v_exp, v_obs;
    reg [8*200-1:0] line;
    reg [8*4-1:0]   verdict;
    reg [7:0] d1, d0;
    reg ok;

    logic_ctrl dut (.clk(clk), .reset(reset), .enable(enable), .input_a(a),
                    .input_b(b), .q_comb(q_comb), .q_reg(q_reg));

    // Record one comparison: expected vs observed (=== so x/z are compared exactly).
    task rec(input [8*14-1:0] grp, input [8*16-1:0] tid, input [8*52-1:0] name,
             input exp_s, input obs_s);
        begin
            checks = checks + 1;
            if (exp_s === obs_s) verdict = "PASS"; else begin verdict = "FAIL"; fails = fails + 1; end
            $fdisplay(fout, "%0s,%0s,%0s,%b,%b,%0s", tid, grp, name, exp_s, obs_s, verdict);
            $display("[%0s] %0s %0s expected=%b observed=%b %0s", grp, tid, name, exp_s, obs_s, verdict);
        end
    endtask

    // Clock pulse; inputs settle 2 ns before the rising edge (no same-time race).
    task tick; begin #2 clk = 1; #5 clk = 0; #3; end endtask

    // Parse a practice-data line: ok=1 only if 6 fields present and every bit is 0/1.
    task parse(input [8*200-1:0] l);
        begin
            n = $sscanf(l, "%*c%d,%d,%d,%d,%d,%d", id, v_reset, v_enable, v_a, v_b, v_exp);
            ok = (n == 6) && (v_reset>=0) && (v_reset<=1) && (v_enable>=0) && (v_enable<=1)
                          && (v_a>=0) && (v_a<=1) && (v_b>=0) && (v_b<=1) && (v_exp>=0) && (v_exp<=1);
        end
    endtask

    task name_id(input integer k); begin d1 = 8'h30 + (k/10); d0 = 8'h30 + (k%10); end endtask

    initial begin
        $dumpfile("evidence/wave.vcd"); $dumpvars(0, tb_logic_ctrl);
        fout = $fopen("evidence/tb_report.csv", "w");
        $fdisplay(fout, "check_id,group,description,expected,observed,status");

        // ---- G0: power-up value (before any clock edge) ----
        #1; rec("POWERUP", "PWR", "q_reg is 0 before the first clock edge", 1'b0, q_reg);

        // ---- G1: combinational output vs expected_output (practice data) ----
        fin = $fopen("inputs/practice-data_original.csv", "r");
        r = $fgets(line, fin);
        while (!$feof(fin)) begin
            r = $fgets(line, fin);
            if (r > 1) begin
                parse(line);
                if (!ok) begin $display("Unexpected parse failure"); fails = fails + 1; end
                else begin
                    reset = v_reset; enable = v_enable; a = v_a; b = v_b; #1;
                    name_id(id); rows = rows + 1;
                    rec("COMBINATIONAL", {"COMB_T", d1, d0}, "q_comb vs expected_output", v_exp[0], q_comb);
                end
            end
        end
        $fclose(fin);

        // ---- G2: Task 01 truth table as an independent reference (observed_output column) ----
        fin = $fopen("from_task01_truth_table/truth_table.csv", "r");
        r = $fgets(line, fin);
        while (!$feof(fin)) begin
            r = $fgets(line, fin);
            if (r > 1) begin
                n = $sscanf(line, "%*c%d,%d,%d,%d,%d,%d,%d", id, v_reset, v_enable, v_a, v_b, v_exp, v_obs);
                if (n != 7) begin $display("Unexpected truth-table parse failure"); fails = fails + 1; end
                else begin
                    reset = v_reset; enable = v_enable; a = v_a; b = v_b; #1;
                    name_id(id);
                    rec("TASK01_TT", {"TT1_T", d1, d0}, "q_comb vs Task 01 truth table", v_obs[0], q_comb);
                end
            end
        end
        $fclose(fin);

        // ---- G3: registered output after one clock edge, rows applied in order ----
        fin = $fopen("inputs/practice-data_original.csv", "r");
        r = $fgets(line, fin);
        while (!$feof(fin)) begin
            r = $fgets(line, fin);
            if (r > 1) begin
                parse(line);
                if (ok) begin
                    reset = v_reset; enable = v_enable; a = v_a; b = v_b; tick;
                    name_id(id);
                    rec("REGISTERED", {"REG_T", d1, d0}, "q_reg after clock edge vs expected_output", v_exp[0], q_reg);
                end
            end
        end
        $fclose(fin);

        // ---- G4: validation cases (normal / missing / constraint violation) ----
        reset = 0; enable = 1; a = 1; b = 1; tick;
        rec("VALIDATION", "V01", "normal input: q_reg=1 after edge", 1'b1, q_reg);

        fin = $fopen("inputs/synthetic-negative-cases.csv", "r");
        r = $fgets(line, fin); r = $fgets(line, fin); parse(line);
        $display("N01 fields parsed=%0d (6 required) accepted=%b", n, ok);
        rec("VALIDATION", "V02", "blank input_b in CSV is rejected (accepted=0)", 1'b0, ok);
        r = $fgets(line, fin); parse(line);
        $display("N02 fields parsed=%0d accepted=%b", n, ok);
        rec("VALIDATION", "V03", "input_a=2 in CSV is rejected (accepted=0)", 1'b0, ok);
        $fclose(fin);

        a = 1'bz; #1;
        rec("VALIDATION", "V04", "floating input_a=z gives x instead of silent 0", 1'bx, q_comb);

        // ---- G5: reset behavior ----
        a = 1; reset = 1; #1;
        rec("RESET", "R01", "reset priority: q_comb=0 when reset=1", 1'b0, q_comb);
        reset = 0; #1; tick;                       // q_reg = 1
        reset = 1; #1;
        rec("RESET", "R02", "sync reset: q_reg unchanged before edge", 1'b1, q_reg);
        tick;
        rec("RESET", "R03", "sync reset: q_reg cleared on edge", 1'b0, q_reg);
        reset = 0; enable = 0; tick;
        rec("RESET", "R04", "enable=0 blocks output", 1'b0, q_reg);

        $fclose(fout);
        $display("==== Practice rows: %0d | checks: %0d | failures: %0d ====", rows, checks, fails);
        if (fails == 0 && rows == 16) $display("TESTBENCH STATUS: COMPLETE - ALL TESTS PASSED");
        else                          $display("TESTBENCH STATUS: FAILED");
        $finish;
    end
endmodule
