# Task 03: Simulate Testbench

**All data is synthetic** (fictional practice case). No credentials, personal data or real systems are used.

## What this submission contains
This folder brings together all three tasks:

| Item | Location |
|------|----------|
| **Testbench (Task 03 deliverable)** | `tb_logic_ctrl.v` |
| Design under test: Verilog from Task 02 | `from_task02_verilog/logic_ctrl.v` |
| Truth table from Task 01 | `from_task01_truth_table/truth_table.csv` (also shown below) |
| Inputs | `inputs/practice-data_original.csv`, `inputs/data-dictionary.csv`, `inputs/synthetic-negative-cases.csv` |
| Excel test report | `Task03_Testbench_Report.xlsx` |
| Completed validation template | `validation-template_completed.csv` |
| Evidence | `evidence/sim-log.txt`, `evidence/tb_report.csv`, `evidence/wave.vcd`, `evidence/mutation-check.txt` |
| Reproduce | `run.sh` |

## Truth table (from Task 01)
`output = NOT reset AND enable AND input_a AND input_b`. Reset has priority.

| reset | enable | input_a | input_b | output |
|:-----:|:------:|:-------:|:-------:|:------:|
| 0 | 1 | 1 | 1 | **1** |
| 0 | all other combinations | | | 0 |
| 1 | x | x | x | 0 |

The full 16-row table is `from_task01_truth_table/truth_table.csv` and the Excel sheet "Truth Table (Task 01)".

## Design under test (from Task 02)
`logic_ctrl` has outputs `q_comb` (the truth-table value) and `q_reg` (`q_comb` registered on the rising clock edge). Assumptions carried from Tasks 01 and 02: single clock, rising edge, synchronous active-high reset with priority over enable and both inputs, power-up value 0, inputs strictly 0 or 1.

## How the testbench works
`tb_logic_ctrl.v` is self-checking. Every check compares an expected value to the observed value with `===` (so `x` and `z` are compared exactly) and writes a PASS/FAIL row to `evidence/tb_report.csv`.

| Group | Checks | What it compares |
|-------|:------:|------------------|
| POWERUP | 1 | `q_reg` is 0 before the first clock edge |
| COMBINATIONAL | 16 | `q_comb` vs `expected_output` for each practice row |
| TASK01_TT | 16 | `q_comb` vs the Task 01 truth table (independent second reference) |
| REGISTERED | 16 | `q_reg` after a clock edge vs `expected_output`, rows applied in order |
| VALIDATION | 4 | normal input; blank field rejected; out-of-range value rejected; floating input gives `x` |
| RESET | 4 | reset priority; synchronous reset timing (2 checks); enable=0 |
| **Total** | **57** | |

The testbench ends with `TESTBENCH STATUS: COMPLETE - ALL TESTS PASSED` only if there are 0 failures and all 16 practice rows were read.

## Original-to-output workflow
```
practice-data.csv (original) --> inputs/practice-data_original.csv (working copy)
inputs/synthetic-negative-cases.csv (synthetic extras)
from_task01_truth_table/truth_table.csv (Task 01 output)
        |
        v
tb_logic_ctrl.v  drives  from_task02_verilog/logic_ctrl.v   (Icarus Verilog)
        |
        v
evidence/tb_report.csv, sim-log.txt, wave.vcd --> Task03_Testbench_Report.xlsx
```

**Reproduce:** install Icarus Verilog (tested 12.0), keep the folder structure unchanged, run `bash run.sh`. The last log line should read `TESTBENCH STATUS: COMPLETE - ALL TESTS PASSED`.

## Results (observed from the simulation run)
57 checks, 57 PASS, 0 FAIL. The Excel report shows the same totals, calculated by formulas from the recorded results.

| ID | Validation case | Expected | Observed | Result |
|----|-----------------|----------|----------|--------|
| T01 | Normal input | 1 | 1 | PASS |
| T02 | Missing input (blank `input_b`) | Rejected | Rejected (4 of 6 fields) | PASS |
| T03 | Constraint violation (`input_a`=2) | Rejected | Rejected | PASS |
| T04 | Reset priority | 0 | 0 | PASS |
| T05 | Synchronous reset timing | 1 then 0 | 1 then 0 | PASS |
| T06 | Enable=0 blocks output | 0 | 0 | PASS |
| T07-T09 | 16 rows: combinational, Task 01 table, registered | 16 of 16 each | 16 of 16 each | PASS |

**Testbench sensitivity:** four deliberately broken copies of the design (reset ignored, AND changed to OR, enable ignored, register capturing the wrong signal) each made the testbench report FAILED, with 3, 23, 4 and 4 failing checks (`evidence/mutation-check.txt`). This shows the checks can fail, so the passes are meaningful.

## Changes made
- Converted line endings of the input CSVs (CRLF to LF) so the Verilog file reader parses them. Values unchanged.
- The practice data supplied for Task 03 is identical to Task 01 and Task 02.
- While building the Excel report, a check of the calculated totals showed one test (V04) was recorded in the wrong column. Its description contained a comma, which broke the CSV row. I removed the comma from the description in the testbench, reran the simulation and the sensitivity check, and rebuilt the workbook. All results above are from the rerun.

## Limitations
- RTL simulation only: no timing analysis, gate-level simulation or hardware test.
- Clock and reset behavior is an assumption (the data has no clock); asynchronous reset and multiple clocks are not covered.
- "Missing input" and "constraint violation" are tested at the CSV level (the testbench parser) and, for floating pins, as `z`/`x`. The module's ports are single bits and cannot receive a value like 2.
- Small data set (16 rows plus 2 synthetic negatives); the results come from a single run. The failure counts on the Excel "Sensitivity Check" sheet were typed from `mutation-check.txt`.
