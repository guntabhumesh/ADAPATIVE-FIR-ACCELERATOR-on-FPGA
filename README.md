# Adaptive FIR Accelerator on FPGA

## 16-Tap DENLMS Adaptive FIR Filter for Real-Time ECG Noise Cancellation

This project implements a **16-tap adaptive FIR filter using the Data-Error Normalized Least Mean Squares (DENLMS) algorithm** on a **Digilent Basys3 Artix-7 FPGA**.

The accelerator is designed to remove noise from ECG signals, including **power-line interference, baseline wander, and Gaussian noise**. The design uses **Q1.15 fixed-point arithmetic**, pipelined hardware architecture, and UART communication for transferring ECG samples between the PC and FPGA.

The implemented hardware achieved a reported **+6.39 dB SNR improvement** with error-free UART communication.

---

## Key Features

* 16-tap adaptive FIR filter
* DENLMS adaptive filtering algorithm
* Real-time ECG noise cancellation
* Q1.15 fixed-point arithmetic
* Pipelined datapath
* FPGA implementation on Basys3 Artix-7
* UART RX/TX for data transfer
* Hardware multiplication and MAC operations
* Dynamic step-size calculation
* Reciprocal calculation using Newton-Raphson
* Saturation logic for fixed-point results
* MATLAB/Python-compatible input/output data files

---

## System Overview

```text
             PC / ECG Data
                  |
                  | UART
                  v
             +---------+
             | UART RX |
             +----+----+
                  |
                  v
        +-------------------+
        | 16-Tap DENLMS FIR |
        |     Accelerator   |
        +-------------------+
                  |
                  | Filtered ECG
                  v
             +---------+
             | UART TX |
             +----+----+
                  |
                  | UART
                  v
             PC / Output
```

---

## DENLMS Algorithm

The adaptive FIR filter continuously updates its coefficients according to the input signal and error.

For an input sequence:

```text
x(n), x(n-1), ..., x(n-15)
```

the filter output is calculated as:

```text
y(n) = Σ w(i) × x(n-i)
```

where:

* `x(n)` = input sample
* `w(i)` = adaptive filter coefficient
* `y(n)` = filter output

The error is:

```text
e(n) = d(n) - y(n)
```

where:

* `d(n)` = desired/reference signal
* `y(n)` = estimated signal
* `e(n)` = filtering error

The filter coefficients are then updated based on the normalized error and adaptive step size.

---

# Hardware Architecture

The main datapath is divided into multiple hardware blocks.

```text
                   Input ECG
                      |
                      v
              +---------------+
              | Tap Delay Line|
              +-------+-------+
                      |
                      v
              +---------------+
              |     MAC       |
              | 16-Tap FIR    |
              +-------+-------+
                      |
                      v
              +---------------+
              | Error Compute |
              +-------+-------+
                      |
             +--------+--------+
             |                 |
             v                 v
       Power Calculation   Reciprocal
             |                 |
             +--------+--------+
                      |
                      v
                Dynamic μ
                      |
                      v
              Weight Update
                      |
                      v
                New Weights
```

---

# Main RTL Modules

| Module            | Function                                     |
| ----------------- | -------------------------------------------- |
| `fpga_top.v`      | FPGA-level top module                        |
| `top.v`           | Main DENLMS processing module                |
| `tap.v`           | Implements the tap delay structure           |
| `mac.v`           | Performs multiply-accumulate operations      |
| `power.v`         | Calculates signal power                      |
| `reciprocal.v`    | Calculates reciprocal using iterative method |
| `dynamic.v`       | Generates dynamic adaptation step size       |
| `weight.v`        | Updates adaptive filter coefficients         |
| `satureate.v`     | Performs fixed-point saturation              |
| `uart_rx.v`       | Receives data from PC                        |
| `uart_tx.v`       | Transmits processed data                     |
| `clk_wiz_25mhz.v` | Generates required clock                     |
| `tb_denlms.v`     | Simulation testbench                         |
| `basys3.xdc`      | Basys3 FPGA pin constraints                  |

These modules are present in the repository.

---

# Fixed-Point Representation

The design uses **Q1.15 fixed-point arithmetic**.

A 16-bit value is represented as:

```text
+----------------+----------------+
| Sign / Integer | Fraction       |
|      1 bit     |     15 bits    |
+----------------+----------------+
```

The numerical value is:

```text
Value = Integer / 2^15
```

For example:

```text
0.5 × 2^15 = 16384
```

Therefore:

```text
0.5 → 16'h4000
```

Using fixed-point arithmetic avoids the hardware cost of floating-point computation and makes the design suitable for FPGA implementation.

---

# MAC Architecture

The FIR output requires multiple multiply-accumulate operations:

```text
y(n) = w0x0 + w1x1 + ... + w15x15
```

For a 16-tap filter, the accelerator processes:

```text
16 input samples
16 filter coefficients
16 multiplication operations
```

The MAC architecture is pipelined to improve throughput and timing.

---

# Adaptive Weight Update

The adaptive coefficients are continuously updated according to the DENLMS algorithm.

Conceptually:

```text
Current Weight
      +
Weight Correction
      |
      v
Updated Weight
```

This allows the filter to adapt to changing noise characteristics instead of using fixed FIR coefficients.

---

# Noise Cancellation

The project targets ECG noise cancellation.

The input signal can contain:

* Power-line interference
* Baseline wander
* Gaussian noise

The adaptive filter estimates the unwanted noise component and updates its coefficients to minimize the filtering error.

```text
Clean ECG + Noise
       |
       v
 Adaptive FIR
       |
       v
Filtered ECG
```

The repository includes sample ECG input/reference files:

```text
noisy_ecg_input.txt
clean_ecg_ref.txt
```

which are used for simulation and verification.

---

# UART Communication

UART is used as the communication interface between the PC and FPGA.

```text
PC
 |
 | UART
 v
UART RX
 |
 v
DENLMS Accelerator
 |
 v
UART TX
 |
 | UART
 v
PC
```

### UART RX

Receives ECG samples from the PC and supplies them to the filtering datapath.

### UART TX

Transmits the filtered ECG output back to the PC for analysis.

This allows the FPGA implementation to operate with externally supplied ECG data rather than requiring all test data to be stored internally.

---

# Simulation

The repository contains a dedicated testbench:

```text
tb_denlms.v
```

Simulation can be performed using noisy ECG input data and a clean reference signal.

```text
Noisy ECG
    |
    v
DENLMS Simulation
    |
    v
Filtered ECG
    |
    v
Compare with Clean Reference
```

The resulting output can be analyzed to determine the effectiveness of the adaptive filter.

---

# FPGA Implementation

### Target FPGA

**Digilent Basys3**

* FPGA: AMD/Xilinx Artix-7
* Device: `XC7A35T`
* FPGA development board: Basys3

The repository includes a Basys3 constraint file:

```text
basys3.xdc
```

for FPGA pin assignments.

---

# Clock

A dedicated clock-generation module is included:

```text
clk_wiz_25mhz.v
```

The design uses a generated **25 MHz clock** for the FPGA implementation.

---

# Data Flow

The complete hardware data flow is:

```text
             Noisy ECG
                |
                v
             UART RX
                |
                v
        +---------------+
        | Tap Delay Line|
        +-------+-------+
                |
                v
        +---------------+
        | 16-Tap MAC    |
        +-------+-------+
                |
                v
          Filter Output
                |
                +----------------+
                |                |
                v                v
          Error Calculation   UART TX
                |
                v
        Power / Reciprocal
                |
                v
          Dynamic Step μ
                |
                v
          Weight Update
                |
                v
        Updated Coefficients
                |
                +----> FIR Filter
```

---

# Verification

The design is verified using simulation before FPGA deployment.

The verification flow includes:

1. Generate or provide noisy ECG input.
2. Apply the input samples to the DENLMS filter.
3. Calculate the filtered output.
4. Compare the output with the clean ECG reference.
5. Analyze filtering performance.
6. Transfer the design to the Basys3 FPGA.
7. Send ECG samples through UART.
8. Receive filtered samples through UART.
9. Analyze the hardware output.

---

# Results

The implemented FPGA design achieved:

```text
SNR Improvement: +6.39 dB
UART Communication: Error-free
```

The result demonstrates noise reduction using the hardware adaptive filtering architecture.

A hardware result image is also included in the repository:

```text
result on fpga.png
```

---

# Technologies Used

* **Verilog HDL**
* **Xilinx Vivado**
* **Basys3 Artix-7 FPGA**
* **Q1.15 Fixed-Point Arithmetic**
* **DENLMS Adaptive Filtering**
* **UART**
* **DSP / MAC Architecture**
* **Pipelined RTL Design**

---

# Project Structure

```text
ADAPATIVE-FIR-ACCELERATOR-on-FPGA/
│
├── fpga_top.v
├── top.v
├── tap.v
├── mac.v
├── power.v
├── reciprocal.v
├── dynamic.v
├── weight.v
├── satureate.v
│
├── uart_rx.v
├── uart_tx.v
├── clk_wiz_25mhz.v
│
├── tb_denlms.v
│
├── noisy_ecg_input.txt
├── clean_ecg_ref.txt
├── basys3.xdc
│
└── result on fpga.png
```

---

# Applications

Adaptive FIR filtering can be used in:

* ECG signal processing
* Biomedical signal processing
* Audio noise cancellation
* Communication systems
* Sensor signal conditioning
* Real-time DSP systems

---

# Future Improvements

Possible extensions include:

* Increasing the number of FIR taps
* Further pipeline optimization
* DSP48-based multiplier optimization
* AXI-stream interface
* DMA-based data transfer
* Higher-throughput UART/SPI interfaces
* Real-time ECG visualization
* Hardware resource and power optimization
* FPGA resource utilization analysis

---

# Author

**Gunta Bhumesh**

Electronics & Communication Engineering

Interested in:

**VLSI | RTL Design | FPGA | DSP | SystemVerilog | UVM | SoC Design**

## Repository

[GitHub Repository](https://github.com/guntabhumesh/ADAPATIVE-FIR-ACCELERATOR-on-FPGA)
