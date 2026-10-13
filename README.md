# ⚡ 32-bit RISC-V Processor

### Five-Stage Pipelined Architecture | Verilog HDL | Xilinx Vivado

A 32-bit pipelined RISC-V processor designed from RTL, featuring data forwarding, hazard detection, branch handling, and simulation-based verification.

**Current focus:** Building a reliable processor baseline before implementing and measuring low-power optimizations.

<p align="center">

  <img src="https://img.shields.io/badge/HDL-Verilog-blue?style=for-the-badge" alt="Verilog"/>
  <img src="https://img.shields.io/badge/Architecture-RISC--V-8A2BE2?style=for-the-badge" alt="RISC-V"/>
  <img src="https://img.shields.io/badge/Pipeline-5--Stage-orange?style=for-the-badge" alt="Five-stage pipeline"/>
  <img src="https://img.shields.io/badge/Tool-Xilinx%20Vivado-red?style=for-the-badge" alt="Xilinx Vivado"/>

</p>

---

## 🧠 Architecture

The processor follows the classic five-stage pipeline.

```mermaid
flowchart LR
    A["IF<br/>Instruction Fetch"] --> B["ID<br/>Instruction Decode"]
    B --> C["EX<br/>Execute"]
    C --> D["MEM<br/>Memory Access"]
    D --> E["WB<br/>Write Back"]
    E -. "Register update" .-> B

    style A fill:#17365D,color:#FFFFFF,stroke:#5B9BD5
    style B fill:#17365D,color:#FFFFFF,stroke:#5B9BD5
    style C fill:#17365D,color:#FFFFFF,stroke:#5B9BD5
    style D fill:#17365D,color:#FFFFFF,stroke:#5B9BD5
    style E fill:#17365D,color:#FFFFFF,stroke:#5B9BD5
```

| Stage | Responsibility |
|:---:|---|
| **IF** | Fetch instruction and calculate the next PC |
| **ID** | Decode instruction, read registers, generate control signals |
| **EX** | ALU operations, address calculation, branch decisions |
| **MEM** | Perform load and store operations |
| **WB** | Write results back to the register file |

### ⚙️ Key Features

- 32-bit datapath and register architecture
- Five-stage pipelined execution
- Forwarding unit for data dependencies
- Hazard detection and load-use stall handling
- Pipeline flushes for control-flow changes
- Branch and jump target handling
- Instruction memory, data memory, and register file
- Regression testing and Vivado implementation analysis

---

## 📋 Supported Instructions

| Category | Instructions |
|---|---|
| Arithmetic | `ADD`, `SUB`, `ADDI` |
| Logical | `AND`, `OR`, `XOR`, `ANDI`, `ORI`, `XORI` |
| Shift | `SLL`, `SRL` |
| Memory | `LW`, `SW` |
| Branch | `BEQ`, `BNE` |
| Jump | `JAL`, `JALR` |

*The implementation targets this instruction subset; it is not a complete implementation of every RISC-V extension.*

---

## 🧪 Verification & Implementation

The baseline has been tested with a processor regression testbench covering instruction execution, forwarding, hazards, memory operations, branches, and jumps.

The regression was reported as passing.

Vivado is used to synthesize and implement the design and examine:

- FPGA resource utilization
- Static timing analysis
- Design-rule checks
- Estimated on-chip power

**Note:** FPGA power estimates depend on the target device, constraints, and switching activity. They are estimates, not measurements of a fabricated processor.

---

## 🔋 Low-Power Development Roadmap

The next phase is to investigate power reduction while preserving the existing instruction behavior.

| Phase | Planned work |
|---|---|
| 01 | Establish a reproducible baseline for power and timing |
| 02 | Optimize pipeline register enables and unnecessary state updates |
| 03 | Reduce unnecessary datapath switching through operand isolation |
| 04 | Qualify data-memory accesses |
| 05 | Explore a defined sleep and wake-up mechanism |
| 06 | Compare baseline and optimized designs for power, timing, and energy |

*These are planned optimizations, not claims about features already implemented.*

---

## 🛠️ Tools & Technologies

- **HDL:** Verilog
- **Processor architecture:** RISC-V, five-stage pipeline
- **Design and implementation:** Xilinx Vivado
- **Version control:** Git and GitHub

---

## 📁 Project Structure

```text
RISC-V-5Stage-Processor/
├── RISC_V_5Stage_Processor.xpr
├── RISC_V_5Stage_Processor.srcs/
│   ├── sources_1/
│   │   └── new/          # Verilog RTL modules
│   ├── sim_1/            # Simulation testbench
│   └── constrs_1/        # XDC constraints
├── timing_summary.rpt
├── drc_report.rpt
└── README.md
```

*Generated Vivado files and folders may vary by project configuration.*

---

## 🚀 Getting Started

1. Clone this repository:

   ```bash
   git clone https://github.com/parcosm04/RISC-V-5Stage-Processor.git
   ```

2. Open `RISC_V_5Stage_Processor.xpr` in Xilinx Vivado.

3. Confirm the source files and simulation testbench are available.

4. Run behavioral simulation before synthesis or implementation.

5. Review timing and utilization reports for the selected FPGA target.

---

## 🎯 Project Objective

The goal is to develop a verified pipelined processor and progressively explore low-power RTL techniques using measurable, reproducible comparisons.

The emphasis is on **correctness first, optimization second, and evidence-based results throughout**.

---

### Author

**Pankaj Pandit**

*Digital Design · Computer Architecture · RISC-V · Low-Power Systems*

[GitHub Repository](https://github.com/parcosm04/RISC-V-5Stage-Processor)
