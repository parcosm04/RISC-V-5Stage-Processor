\# 32-bit Five-Stage Pipelined RISC-V Processor



A 32-bit RISC-V processor designed using \*\*Verilog HDL\*\* and \*\*Xilinx Vivado\*\*, implementing a five-stage pipeline with forwarding, hazard detection, and control-flow handling.



\## Overview



This project focuses on designing, simulating, and analyzing a pipelined processor based on a subset of the RISC-V instruction set architecture (ISA). The current implementation serves as the baseline for future low-power optimization.



\## Architecture



The processor follows a five-stage pipeline:



1\. \*\*IF — Instruction Fetch:\*\* Fetches instructions using the program counter.

2\. \*\*ID — Instruction Decode:\*\* Decodes instructions and reads register operands.

3\. \*\*EX — Execute:\*\* Performs ALU operations, address calculations, and branch comparisons.

4\. \*\*MEM — Memory Access:\*\* Handles load and store operations.

5\. \*\*WB — Write Back:\*\* Writes results to the register file.



\## Features



\- 32-bit datapath

\- Five-stage pipelined architecture

\- Verilog HDL implementation

\- Data forwarding and hazard detection

\- Load-use hazard handling

\- Branch and jump control-flow support

\- Register file and data memory

\- Simulation-based functional verification

\- Synthesis, timing, and resource-utilization analysis using Vivado



\## Supported Instructions



The current design targets the following instruction subset:



| Category | Instructions |

|---|---|

| Arithmetic | `ADD`, `SUB`, `ADDI` |

| Logical | `AND`, `OR`, `XOR`, `ANDI`, `ORI`, `XORI` |

| Shift | `SLL`, `SRL` |

| Memory | `LW`, `SW` |

| Branch | `BEQ`, `BNE` |

| Jump | `JAL`, `JALR` |



\## Tools and Technologies



\- Verilog HDL

\- Xilinx Vivado

\- Git and GitHub

\- Simulation testbenches



\## Verification



The processor has been tested using a regression testbench covering arithmetic and logical operations, data forwarding, load-use hazards, memory operations, branches, and jumps.



The current baseline regression has been reported as passing. Detailed test results and reproducible simulation instructions will be documented as the verification workflow is finalized.



\## Implementation Analysis



Vivado is used to synthesize and implement the design and inspect timing and resource utilization.



Power estimates depend on the target device, constraints, and switching-activity assumptions. They should not be interpreted as measured silicon power consumption.



\## Upcoming Work: Low-Power Optimization



The next development phase will investigate:



\- Pipeline register clock-enable optimization

\- Reduction of unnecessary datapath switching

\- Qualification of data-memory accesses

\- Operand isolation where beneficial

\- A defined sleep and wake-up mechanism

\- Before-and-after power and energy comparisons



These features are planned work and are not claimed as implemented in the current baseline.



\## Repository Structure



```text

RISC-V-5Stage-Processor/

├── RISC\_V\_5Stage\_Processor.xpr

├── RISC\_V\_5Stage\_Processor.srcs/

│   ├── sources\_1/

│   ├── sim\_1/

│   └── constrs\_1/

├── timing\_summary.rpt

├── drc\_report.rpt

└── README.md

```



\*The exact folder structure may vary with the Vivado project configuration.\*



\## Future Improvements



\- Expand automated regression coverage

\- Add architecture and datapath diagrams

\- Improve power estimation using realistic switching activity

\- Develop and compare a low-power processor variant

\- Document measured timing, utilization, and energy results



\## Author



\*\*Pankaj Pandit\*\*



This project is a continuing exploration of processor architecture, RTL design, verification, and low-power digital systems.

