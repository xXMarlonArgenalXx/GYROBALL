# GYROBALL

### FPGA-Based Motion-Controlled Maze Game

**Stevens Institute of Technology — Real-Time and Embedded Systems**  
**Fall 2026**

Developed by Savini Amaradiwakara, Marlon Argenal, and Jacoby Blanke.

---

## Table of Contents

- [Project Overview](#project-overview)
- [Expected Game Behavior](#expected-game-behavior)
- [Hardware and Software Requirements](#hardware-and-software-requirements)
- [System Architecture](#system-architecture)
- [Clock Configuration](#clock-configuration)
- [System Inputs and Outputs](#system-inputs-and-outputs)
- [Accelerometer and SPI Communication](#accelerometer-and-spi-communication)
- [Maze Generation](#maze-generation)
- [VGA Graphics and Rendering](#vga-graphics-and-rendering)
- [Ball Movement and Gameplay Mechanics](#ball-movement-and-gameplay-mechanics)
- [Implementation and Major Modifications](#implementation-and-major-modifications)
- [Game Flow](#game-flow)
- [Running the Project in Vivado](#running-the-project-in-vivado)
- [Testing and Demonstration](#testing-and-demonstration)
- [Challenges Encountered and Solutions](#challenges-encountered-and-solutions)
- [Development Timeline](#development-timeline)
- [Team Contributions](#team-contributions)
- [Future Improvements](#future-improvements)
- [Conclusion](#conclusion)
- [Generative AI Disclosure](#generative-ai-disclosure)
- [References](#references)

<p align="center">
<img width="427" height="321" alt="Screenshot 2026-12-17 174811" src="https://github.com/user-attachments/assets/828f42f2-63e4-4b02-b35a-6602eab6e832" />
</p>

## Project Overview

GYROBALL is an interactive, motion-controlled maze game developed using VHDL and implemented on the Digilent Nexys A7-100T FPGA development board. The project integrates several concepts covered throughout Real-Time and Embedded Systems, including serial communication protocols, finite state machines, clock domain synchronization, procedural generation, and real-time graphics processing. Rather than relying on a conventional processor or external game engine, the system implements its functionality directly through interconnected digital hardware modules.

The player controls a virtual ball by physically tilting the FPGA board. The onboard accelerometer measures changes in acceleration, which are processed by the system and translated into movement within a maze displayed through the VGA interface. The objective is to navigate through the maze while avoiding its walls and reaching the designated exit. Upon successfully completing a level, the system automatically generates another pseudorandom maze, allowing gameplay to continue without requiring a manual reset.


---

## Expected Game Behavior

When the FPGA is programmed, the system initializes its internal clocks, accelerometer interface, and maze generation logic. Once the maze has been generated, the graphics subsystem displays the maze and places the ball near the upper-left entrance. The player can then begin navigating the environment by tilting the development board in the desired direction.

Throughout gameplay, the ball controller continuously processes acceleration measurements and calculates potential changes in the ball's position. Collision detection prevents the ball from passing through maze walls while allowing movement parallel to a wall when only one direction of movement is obstructed. Once the player enters the maze, a one-way entrance mechanism prevents the ball from returning through the starting opening.

The level is completed when the ball crosses the designated exit located at the bottom-right region of the maze. This event triggers the generation of a new maze and returns the ball to its starting position. The process repeats, providing continuous gameplay with different maze layouts.

---

## Hardware and Software Requirements

### Hardware

- Digilent Nexys A7-100T FPGA development board
- Onboard ADXL362 three-axis accelerometer
- VGA-compatible monitor or television
- VGA cable or powered VGA-to-HDMI adapter
- USB programming cable
- Computer capable of running Vivado

### Software

- AMD Xilinx Vivado Design Suite
- VHDL
- Xilinx Clocking Wizard IP
- Git and GitHub for version control

The Nexys A7 was selected because it provides the necessary hardware peripherals for implementing the game without requiring additional external sensors or controllers. Its onboard accelerometer serves as the primary gameplay input, while the VGA interface provides the graphical output. The onboard LEDs are also used to visualize acceleration measurements during operation and development.


https://github.com/user-attachments/assets/dd03faf6-1d15-4941-b8e8-e5682603fe1b

---

## System Architecture

The architecture of GYROBALL follows a modular design in which individual VHDL components are responsible for specific hardware functions. The accelerometer interface acquires motion measurements through SPI communication and transfers these measurements to the gameplay clock domain. The ball controller processes the received data to determine movement, calculate candidate positions, and evaluate potential collisions with the maze.

The maze generation subsystem produces a pseudorandom layout represented by a flattened binary vector. This representation is shared between the maze renderer and ball controller, allowing both modules to operate using the same wall information. The VGA synchronization module provides the pixel coordinates and timing signals required by the graphics subsystem, which determines the appropriate color of each displayed pixel.

All components are interconnected through the top-level module, which coordinates clock generation, signal routing, component instantiation, and automatic level progression. This modular architecture allows individual subsystems to be developed and modified independently while maintaining communication with the rest of the design.

### System Architecture Diagram

<img width="758" height="402" alt="Screenshot 2026-12-17 175126" src="https://github.com/user-attachments/assets/b6dd3367-e638-47c1-816d-06b7fa8d6200" />

### Module Overview

| Module | Function |
|---|---|
| `top.vhdl` | Integrates system components, manages clock domains, and controls level progression. |
| `acl.vhdl` | Initializes the accelerometer and processes acceleration measurements. |
| `spi_master.vhdl` | Implements SPI communication between the FPGA and accelerometer. |
| `maze_gen.vhdl` | Generates pseudorandom maze layouts. |
| `ball_controller.vhdl` | Calculates ball movement and performs collision detection. |
| `game_map.vhdl` | Converts generated maze information into graphical walls. |
| `game_graphics.vhdl` | Renders the ball and game environment. |
| `vga_sync.vhdl` | Generates VGA timing, synchronization signals, and pixel coordinates. |
| `game.xdc` | Defines physical FPGA pin assignments and timing constraints. |
| `clk_wiz_0` | Generates the operating clocks required by the system. |

---

## Clock Configuration

The Nexys A7 provides an onboard 100 MHz oscillator that serves as the primary clock source for the system. However, the VGA interface and accelerometer communication logic operate at different frequencies. To accommodate these requirements, the Xilinx Clocking Wizard IP is used to generate separate 40 MHz and 5 MHz clock signals from the original 100 MHz input.

| Clock | Frequency | Function |
|---|---:|---|
| System clock | 100 MHz | Primary FPGA clock source |
| Pixel clock | 40 MHz | VGA synchronization, graphics, and gameplay logic |
| Accelerometer clock domain | 5 MHz | Accelerometer interface and SPI control logic |

The 40 MHz pixel clock supports the 800 × 600 VGA display configuration and provides the operating clock for the gameplay and graphics subsystems. The 5 MHz clock is used by the accelerometer interface and SPI control logic. The actual SPI serial clock is determined by the configuration of the SPI master.

Because acceleration measurements must be transferred between two different clock domains, synchronization logic is implemented within the top-level module. A toggle-based synchronization mechanism communicates the availability of new acceleration measurements to the gameplay clock domain. The measurement values are held stable during the transfer, allowing the receiving logic to capture updated acceleration data while reducing the risks associated with asynchronous signal transitions.

---

## System Inputs and Outputs

The system primarily interacts with the player through the onboard accelerometer and VGA display. Additional physical signals support serial communication, clock generation, system reset, and debugging. The FPGA pin assignments and electrical standards associated with these interfaces are defined within the `game.xdc` constraints file.

### Physical Inputs

| Input | Description |
|---|---|
| System clock | Onboard 100 MHz oscillator |
| CPU reset | Active-low system reset |
| Accelerometer | Detects physical acceleration and board orientation |
| SPI MISO | Serial data received from the accelerometer |
| Accelerometer interrupt | Interrupt interface from the accelerometer |

### Physical Outputs

| Output | Description |
|---|---|
| VGA Red | Red color component |
| VGA Green | Green color component |
| VGA Blue | Blue color component |
| VGA HSYNC | Horizontal synchronization signal |
| VGA VSYNC | Vertical synchronization signal |
| SPI MOSI | Serial data transmitted to the accelerometer |
| SPI SCLK | SPI communication clock |
| SPI CS | Accelerometer chip-select signal |
| Onboard LEDs | Visual representation of acceleration measurements |

### Internal Control Signals

In addition to its physical interfaces, the system uses several internal signals to coordinate the behavior of its individual hardware modules. These signals communicate maze information, ball position, clock timing, and the current state of maze generation.

| Signal | Description |
|---|---|
| `maze_flat` | Flattened binary representation of the generated maze |
| `maze_done` | Indicates that maze generation has completed |
| `maze_start` | Controls the initiation of maze generation |
| `ball_x` | Horizontal ball position |
| `ball_y` | Vertical ball position |
| `pixel_clk` | Clock used by graphics and gameplay logic |

---

## Accelerometer and SPI Communication

The ADXL362 accelerometer serves as the primary input device for GYROBALL. By measuring acceleration along its axes, the sensor allows the system to determine how the development board is being tilted and translate this information into movement of the virtual ball. The horizontal and vertical acceleration measurements are particularly important because they correspond to movement along the two-dimensional gameplay environment.

Communication between the FPGA and accelerometer is performed using the Serial Peripheral Interface (SPI) protocol. The `spi_master.vhdl` module implements SPI Mode 0 communication using 8-bit transfers, while the `acl.vhdl` module manages accelerometer initialization, register configuration, and acquisition of acceleration measurements.

The SPI interface consists of four primary signals:

- **MOSI:** Master Out, Slave In
- **MISO:** Master In, Slave Out
- **SCLK:** Serial Clock
- **CS:** Chip Select

The SPI master coordinates individual byte transfers using control and status signals that indicate when a transaction should begin, whether the interface is busy, and when received data is available. The accelerometer controller uses these signals to perform the transactions required to configure the sensor and obtain measurement data.

Once acceleration measurements have been acquired, they are transferred to the gameplay clock domain and provided to the ball controller. This establishes a direct relationship between the physical movement of the FPGA board and the movement of the ball displayed on the screen.

---

## Maze Generation

The maze generation subsystem is responsible for producing pseudorandom maze layouts that can be used throughout gameplay. Rather than storing a predetermined collection of mazes, the system generates its layouts algorithmically using a randomized Growing Tree approach. This allows the same hardware architecture to produce different environments without requiring a separate stored map for every level.

The algorithm maintains a collection of active cells and uses pseudorandom values to select cells and evaluate available directions. When an unvisited neighboring cell is identified, the corresponding walls are removed to establish a passage between the two cells. Cells that no longer have available unvisited neighbors are removed from the active collection. The generation process continues until the active collection is exhausted.

### Pseudorandom Number Generation

A Linear Feedback Shift Register (LFSR) is used to produce the pseudorandom values required by the maze generation algorithm. These values influence active-cell selection and the ordering of available directions, allowing the generation process to produce different maze layouts. The LFSR provides a hardware-oriented approach to pseudorandom number generation without requiring an external random number source or software-based random number generator.

### Maze Representation

The maze consists of a 12 × 12 grid containing a total of 144 cells. Each cell is represented by four binary values corresponding to its north, south, east, and west walls. A complete representation of the maze therefore requires 576 bits, calculated as follows:

$$
12 \times 12 \times 4 = 576
$$

The maze information is stored in a flattened binary vector:

```vhdl
maze_flat : std_logic_vector(575 downto 0);
```

Although the maze is logically organized as a two-dimensional grid, its flattened representation allows the complete layout to be communicated between hardware modules through a single signal. To access the wall information associated with a particular cell, the two-dimensional cell coordinates are converted into a one-dimensional index using the following expression:

```vhdl
idx := 4 * (cy * MAZE_COLS + cx);
```

In this expression, `cx` represents the horizontal cell coordinate, `cy` represents the vertical cell coordinate, and `MAZE_COLS` represents the number of columns in the maze. Multiplying the calculated cell number by four identifies the starting position of that cell's wall information within `maze_flat`.

This representation is particularly important to the overall architecture because it allows the maze renderer and ball controller to access the same wall definitions. Consequently, the generated maze can be used for both graphical rendering and gameplay collision detection.

### Maze Generation FSM

The maze generation process is controlled by a finite state machine that coordinates initialization, active-cell selection, direction evaluation, passage carving, and completion. Organizing the algorithm into sequential states allows the generation process to be implemented as clock-driven hardware rather than as a conventional software loop.

The `maze_done` signal indicates whether maze generation has completed. This signal is used by other modules to determine when the generated maze is available for rendering and gameplay.

<!-- maze gen image here -->

---

## VGA Graphics and Rendering

GYROBALL uses the VGA interface to display the maze and virtual ball at a resolution of 800 × 600 pixels. The graphics architecture is divided into three primary components: VGA synchronization, maze rendering, and game graphics. Each component performs a different function, but all three operate together to produce the final visual output.

### VGA Synchronization

The `vga_sync.vhdl` module establishes the horizontal and vertical timing required by the VGA interface. It generates synchronization signals and continuously updates the current pixel coordinates, allowing the graphics modules to determine which location on the screen is being evaluated. These coordinates are used to decide whether a particular pixel belongs to a wall, the ball, or another region of the gameplay environment.

### Maze Rendering

The `game_map.vhdl` module converts the binary maze representation into visible rectangular walls. For each relevant cell, its grid coordinates are translated into screen coordinates using constants that define the maze origin, cell dimensions, and wall thickness. The corresponding bits in `maze_flat` determine which walls are present and should therefore be displayed.

| Parameter | Value |
|---|---:|
| Maze columns | 12 |
| Maze rows | 12 |
| Horizontal maze origin | 40 pixels |
| Vertical maze origin | 36 pixels |
| Cell width | 60 pixels |
| Cell height | 44 pixels |
| Wall thickness | 8 pixels |

The origin of an individual maze cell can be determined from its horizontal and vertical grid coordinates:

```vhdl
ox := MAZE_X + cx * CELL_WIDTH;
oy := MAZE_Y + cy * CELL_HEIGHT;
```

The calculated origin provides a reference point from which the rectangular boundaries of each wall can be established. The graphics logic evaluates whether the current VGA pixel falls within these boundaries and determines whether the pixel should be displayed as part of a maze wall.

### Game Graphics

The `game_graphics.vhdl` module is responsible for rendering the virtual ball and other graphical elements of the game. Unlike the maze walls, which remain stationary throughout an individual level, the ball's position changes according to the acceleration measurements processed by the ball controller.

The graphics subsystem receives the current ball coordinates and uses them to determine which pixels belong to the ball. By continuously evaluating the current VGA pixel coordinates against the maze and ball geometry, the system produces an interactive graphical environment that responds to player movement in real time.

<!-- vga image if possible -->

---

## Ball Movement and Gameplay Mechanics

The ball controller establishes the relationship between acceleration measurements and movement within the gameplay environment. Rather than directly assigning the acceleration values to screen coordinates, the controller incorporates velocity, friction, and motion dead zones to produce more natural movement. These mechanisms allow the ball to respond to changes in board orientation while gradually reducing movement when the board returns toward a neutral position.

Before updating the ball's actual position, the controller calculates a candidate position representing where the ball would move according to its current velocity. This candidate position is evaluated against the collision boundaries of the generated maze. If the movement does not produce a collision, the candidate coordinate is accepted; otherwise, the corresponding movement is restricted.

Horizontal and vertical movement are evaluated independently, allowing the ball to continue moving along one axis even when movement along the other axis is obstructed. This produces a wall-sliding behavior that improves gameplay responsiveness and allows the player to navigate through narrow passages and around corners.

---

## Implementation and Major Modifications

The initial team implementation established the fundamental architecture required for GYROBALL, including accelerometer communication, VGA rendering, procedural maze generation, and basic ball movement. However, the original collision detection system relied on hardcoded obstacles that were independent of the maze produced by the generation algorithm. Although the displayed maze changed, the physical boundaries evaluated by the ball controller remained fixed.

To resolve this inconsistency and improve the overall gameplay experience, several modifications were introduced to the existing architecture. These modifications primarily affected `ball_controller.vhdl` and `top.vhdl`, establishing dynamic collision detection, improving movement behavior, and introducing automatic level progression.

### 1. Removal of Hardcoded Collision Boundaries

The original ball controller defined its collision boundaries through fixed rectangular obstacles within the `wall_at` function. Because these obstacles were not derived from the generated maze, the visual representation of the environment did not correspond to the boundaries evaluated during movement. This allowed the ball to pass through visible walls or collide with obstacles that were not displayed on the screen.

The hardcoded collision boundaries were removed and replaced with a dynamic system that extracts wall information directly from the generated maze. To establish communication between the maze generator and ball controller, two additional internal input ports were introduced:

```vhdl
maze_flat : IN STD_LOGIC_VECTOR(575 DOWNTO 0);
maze_done : IN STD_LOGIC;
```

The `maze_flat` signal provides the ball controller with the wall information associated with the current maze, while `maze_done` indicates whether that information is ready to be used. By sharing the same maze representation between the graphics and collision detection subsystems, the modified architecture establishes consistency between the displayed environment and its physical boundaries.

### 2. Radius-Based Collision Detection

The original collision detection implementation evaluated several discrete points around the ball to determine whether a proposed movement would intersect an obstacle. Although this approach accounted for the approximate size of the ball, it did not fully represent its circular geometry. A circle-rectangle intersection calculation was introduced to provide a more geometrically accurate method of evaluating collisions.

For each relevant rectangular wall, the collision detection logic determines the closest point on the rectangle to the center of the ball. The horizontal and vertical distances between the ball's center and this closest point are represented by `dx` and `dy`. A collision occurs when the squared distance between these points is less than or equal to the squared radius of the ball:

$$
d_x^2 + d_y^2 \leq r^2
$$

Where:

- `dx` is the horizontal distance to the closest point.
- `dy` is the vertical distance to the closest point.
- `r` is the radius of the ball.

The ball radius is defined as 8 pixels. Comparing squared distances eliminates the need to calculate a square root while preserving the geometric relationship required to determine whether the ball intersects a wall. This makes the calculation suitable for implementation using digital hardware.

<!-- ball collision graph -->

### 3. Neighboring Cell Collision Evaluation

The generated maze contains 144 cells, with each cell potentially containing four walls. Evaluating every wall in the maze during each movement update would introduce unnecessary collision calculations, particularly because the ball can only interact with walls located near its current or candidate position.

To limit the number of collision evaluations, the modified ball controller examines a local 2 × 2 region of neighboring cells. The relevant cell coordinates are determined from the ball's candidate position, after which the corresponding wall information is extracted from `maze_flat`. The screen coordinates of each relevant wall are then calculated and evaluated using the radius-based collision detection method.

This approach limits collision evaluation to a small portion of the maze rather than repeatedly processing the complete environment. It was introduced to reduce the amount of collision logic evaluated during movement while preserving the intended interaction between the ball and nearby walls.

### 4. Independent Axis Movement and Wall Sliding

The original movement system evaluated horizontal and vertical movement independently. This behavior was retained and adapted to the new dynamic collision detection system. Instead of rejecting the entire candidate position whenever a collision occurs, the modified controller evaluates the horizontal and vertical components of movement separately.

For example, when the ball encounters a vertical wall, the horizontal candidate position may be rejected while the vertical coordinate continues to update. Similarly, when the ball encounters a horizontal wall, vertical movement may be restricted while horizontal movement remains possible. This allows the ball to slide along walls rather than becoming completely stationary whenever a collision is detected.

The resulting behavior improves navigation through the maze and maintains the responsiveness of the original motion-control system while incorporating the newly generated collision boundaries.

### 5. One-Way Maze Entrance

The maze entrance is located near the upper-left starting region and provides an opening through which the player can enter the generated environment. However, leaving this opening permanently accessible allows the ball to move backward out of the maze after gameplay has begun.

To address this behavior, a conditional one-way entrance mechanism was introduced within the ball controller. The system evaluates the position of the ball relative to the boundaries of the first maze cell and determines whether the player has entered the maze. Once this condition is satisfied, an internal collision boundary is activated at the western wall of the starting cell.

This additional boundary prevents the ball from returning through the entrance without requiring a visible modification to the displayed maze. The entrance condition is reset during the generation of a new level, allowing the player to enter each newly generated maze normally.

### 6. Automatic Exit Detection

The original implementation generated a maze but did not automatically initiate another level after the player reached the exit. To introduce a continuous gameplay experience, the top-level module was modified to detect when the ball successfully crosses the designated exit boundary.

The exit is located along the eastern boundary of the bottom-right maze cell. The detection logic evaluates the previous and current horizontal positions of the ball together with its vertical position to determine whether a valid crossing has occurred. Evaluating both the previous and current positions allows the system to identify the crossing event rather than simply detecting that the ball is located near the exit.

Once a valid exit crossing is detected, the top-level control logic initiates the maze regeneration sequence.

### 7. Infinite Level Generation

In the original architecture, the maze generator received a constant start signal:

```vhdl
start => '1',
```

Although this configuration allowed the initial maze to be generated, it did not provide the control mechanism required to initiate additional generation cycles during gameplay. To support continuous level progression, the constant start value was replaced with a dynamically controlled signal:

```vhdl
start => maze_start,
```

The top-level module coordinates the regeneration process using the `maze_start` and `maze_done` signals. When the ball crosses the exit, `maze_start` is deasserted to allow the maze generator to leave its completed state. Once `maze_done` is deasserted, the start signal is asserted again to initiate another generation cycle.

During this process, the ball controller returns the ball to its starting position and resets the entrance condition. Once the new maze has been generated, normal gameplay resumes using the updated maze information. This modification allows the player to complete successive levels without manually resetting or reprogramming the FPGA.

### AI-Assisted Development

ChatGPT was consulted when exploring collision detection approaches, developing VHDL modifications, troubleshooting implementation issues, and coordinating the maze regeneration logic.

---

## Game Flow

The gameplay sequence begins with system initialization and procedural maze generation. Once generation is complete, the system initializes the ball's position and enters the active gameplay stage. Acceleration measurements are processed to calculate candidate positions, which are subsequently evaluated against the maze's collision boundaries.

This process continues until the player successfully crosses the designated exit. At that point, the system requests a new maze, resets the relevant gameplay conditions, and repeats the initialization process for the next level.

```mermaid
flowchart TD
    A[System Reset] --> B[Generate Maze]
    B --> C{Maze Generation Complete?}
    C -->|No| B
    C -->|Yes| D[Initialize Ball Position]
    D --> E[Active Gameplay]
    E --> F[Read Accelerometer Measurements]
    F --> G[Calculate Candidate Position]
    G --> H[Evaluate Wall Collisions]
    H --> I[Update Permitted Ball Movement]
    I --> J{Maze Exit Reached?}
    J -->|No| E
    J -->|Yes| K[Request New Maze]
    K --> B
```

---

## Running the Project in Vivado

The following instructions describe how to configure, synthesize, and program GYROBALL using Vivado and the Nexys A7-100T development board.

### Step 1: Obtain the Repository

Clone the repository using the following command:

```bash
git clone https://github.com/xXMarlonArgenalXx/GYROBALL.git
```

Alternatively, download the repository as a ZIP file and extract its contents to a local directory.

### Step 2: Open or Create the Vivado Project

Open Vivado and load the supplied project if available. Alternatively, create a new RTL project targeting the Digilent Nexys A7-100T development board. Ensure that the selected FPGA device corresponds to the hardware being used.

### Step 3: Add Design Sources

Add the following VHDL source files to the project:

```text
top.vhdl
acl.vhdl
spi_master.vhdl
ball_controller.vhdl
maze_gen.vhdl
game_map.vhdl
game_graphics.vhdl
vga_sync.vhdl
```

Set the top-level entity defined within `top.vhdl` as the project top. Vivado should recognize the remaining modules through their component declarations and instantiations.

### Step 4: Add Constraints

Add `game.xdc` to the project's constraints. This file defines the physical pin assignments and electrical standards associated with the system clock, reset, accelerometer interface, VGA output, and onboard LEDs.

### Step 5: Configure the Clocking Wizard

Import the existing Clocking Wizard IP or create an equivalent configuration through the Vivado IP Catalog. The Clocking Wizard should receive the onboard 100 MHz clock and generate the following output frequencies:

| Parameter | Frequency |
|---|---:|
| Input clock | 100 MHz |
| Output clock 1 | 40 MHz |
| Output clock 2 | 5 MHz |

Ensure that the IP name and port assignments correspond to the Clocking Wizard component instantiated within `top.vhdl`. Generate the IP output products before proceeding with synthesis.

### Step 6: Generate the Bitstream

Complete the following operations in Vivado:

1. Run Synthesis.
2. Run Implementation.
3. Generate Bitstream.

Any synthesis, implementation, or timing errors should be resolved before programming the FPGA.

### Step 7: Connect the Hardware

Connect the Nexys A7 to the computer using a USB programming cable and connect its VGA output to a compatible monitor or television. If a VGA-to-HDMI adapter is being used, ensure that the adapter receives external power if required. Power on the development board before opening Vivado Hardware Manager.

### Step 8: Program the FPGA

1. Open Hardware Manager in Vivado.
2. Select **Open Target**.
3. Select **Auto Connect**.
4. Select the detected FPGA device.
5. Select **Program Device**.
6. Load the generated bitstream.

### Step 9: Begin Gameplay

Once programming is complete, the system initializes its internal components and generates the first maze. The maze and ball should appear on the connected display, allowing the player to control the ball by physically tilting the development board.

<!-- INSERT ACTUAL HARDWARE SETUP IMAGE HERE -->

---

## Testing and Demonstration

The integrated system was demonstrated using the Nexys A7 FPGA and a connected display. Hardware testing was an important part of the development process because the project depended on the interaction between physical acceleration measurements, real-time movement calculations, collision detection, and VGA graphics.

The following table identifies the primary functional behaviors used to evaluate the integrated system.

| Test | Expected Behavior |
|---|---|
| Accelerometer response | Tilting the board changes the direction of ball movement. |
| VGA output | The maze and ball appear on the connected display. |
| Maze generation | The system produces a navigable maze layout. |
| Dynamic wall collision | The ball cannot pass through generated walls. |
| Wall sliding | The ball can move parallel to an obstructing wall. |
| One-way entrance | The ball cannot return through the entrance after entering. |
| Exit detection | Crossing the designated exit initiates regeneration. |
| Level regeneration | A new maze is generated and the ball returns to its starting position. |
| System reset | The system returns to its initialization sequence. |

---

## Challenges Encountered and Solutions

### Gameplay and Collision Detection

One of the most significant challenges encountered during development was establishing consistency between the generated maze and the collision detection system. Although the initial implementation successfully displayed a procedurally generated maze, the ball controller continued to evaluate fixed obstacles that were unrelated to the displayed environment. Resolving this issue required modifying the communication between the maze generator and ball controller, replacing the hardcoded collision boundaries, and implementing a geometric method of evaluating interactions between the ball and nearby walls.

Additional gameplay challenges involved preserving responsive movement while preventing the ball from passing through walls or escaping through the entrance. These issues were addressed by adapting independent axis movement to the dynamic collision detection system and introducing a conditional entrance boundary. Together, these modifications allowed the generated maze to function as an interactive gameplay environment rather than solely as a graphical representation.

### Continuous Level Progression

Another challenge involved coordinating the generation of additional mazes without manually resetting the FPGA. The original maze generator was configured to begin generation through a constant start signal, which did not provide the control necessary for repeated generation cycles. The top-level architecture was therefore modified to detect successful exit crossings and coordinate the start and completion signals of the maze generator.

The regeneration mechanism also required the ball controller to reset its position and entrance condition whenever a new maze was being generated. Establishing this coordination between the modules allowed the system to transition between levels while maintaining the intended gameplay behavior.

### Clock Configuration and System Integration

The accelerometer interface and VGA graphics subsystem required different operating frequencies, creating additional considerations during system integration. The Clocking Wizard was configured to provide separate clock domains, while synchronization logic was used to transfer acceleration measurements into the gameplay clock domain. Correct component declarations, port assignments, and clock connections were necessary to ensure that the individual modules operated together as a complete system.

### FPGA and Display Connectivity

During hardware testing, the FPGA was not consistently recognized by the computer, preventing the team from programming and evaluating the design. Several potential causes were investigated, including USB connectivity, programming cables, hardware configuration, and Vivado Hardware Manager. Replacing the programming cable ultimately resolved the device recognition issue.

Additional difficulties were encountered when connecting the VGA output to an HDMI-compatible display. Addressing the adapter's power requirements and verifying the physical display connections allowed the system to produce a working video output. These experiences demonstrated the importance of evaluating physical hardware connections alongside software configuration and digital design implementation.

---

## Development Timeline

The development of GYROBALL progressed through several stages, beginning with the implementation of individual hardware subsystems and continuing toward their integration into a complete interactive game. Early development focused on establishing communication with the onboard accelerometer, generating VGA timing signals, and implementing the procedural maze generation algorithm. Once these foundational components were available, the team began integrating the graphical environment with the ball movement system.

Later development focused on resolving inconsistencies between the generated maze and collision detection logic. The introduction of dynamic wall evaluation, radius-based collision calculations, and automatic level progression substantially extended the functionality of the original implementation. The final stages involved hardware troubleshooting, FPGA programming, live demonstration, and preparation of the project documentation.

| Development Phase | Activities |
|---|---|
| Initial development | Accelerometer interface, SPI communication, and VGA synchronization. |
| Maze generation | Procedural generation algorithm and binary maze representation. |
| Graphics development | Maze rendering, ball graphics, and VGA display functionality. |
| System integration | Clock configuration, component interconnection, and signal routing. |
| Initial gameplay | Ball movement, velocity calculations, and original collision boundaries. |
| Gameplay improvements | Dynamic maze collisions and geometric collision detection. |
| Extended functionality | One-way entrance, exit detection, and continuous level generation. |
| Final integration | FPGA programming, hardware troubleshooting, and live demonstration. |
| Documentation | Repository organization, technical diagrams, and presentation materials. |

---

## Team Contributions

The development of GYROBALL was divided among three primary areas: maze generation and graphics, gameplay mechanics, and accelerometer communication. Each team member contributed to a different portion of the architecture, with the individual subsystems subsequently integrated into the complete FPGA implementation.

### Savini Amaradiwakara — Maze Generation and VGA Graphics

- Procedural maze generation.
- Pseudorandom number generation using an LFSR.
- Maze generation finite state machine.
- Dynamic maze rendering.
- Ball and game environment graphics.
- VGA synchronization and display output.

### Marlon Argenal — Gameplay Mechanics and Level Progression

- Dynamic maze-based collision detection.
- Radius-based circle-rectangle collision calculations.
- Neighboring cell collision detection optimization.
- Adaptation of independent axis movement and wall sliding.
- One-way maze entrance.
- Automatic exit detection and infinite level generation.

### Jacoby Blanke — Accelerometer and SPI Communication

- Onboard accelerometer initialization.
- SPI master implementation.
- Accelerometer register configuration and access.
- X, Y, and Z acceleration measurements.
- Sensor data acquisition for motion-controlled gameplay.

---

## Future Improvements

Although GYROBALL establishes the fundamental functionality of an interactive motion-controlled maze game, its modular architecture provides opportunities for further development. Additional gameplay features could include adjustable difficulty levels, variable maze dimensions, a timer, a scoring system, and high-score storage. These additions would provide greater variety and introduce measurable objectives beyond completing individual mazes.

Further technical improvements could focus on acceleration filtering, movement physics, collision detection efficiency, and FPGA resource utilization. Additional graphical elements, animations, and audio feedback could also be incorporated to improve the overall presentation of the game. Because the existing system separates its major functions into individual hardware modules, these improvements could be developed incrementally without requiring a complete redesign of the architecture.

---

## Conclusion

GYROBALL demonstrates how multiple digital hardware subsystems can be integrated to create a real-time interactive application. By combining accelerometer communication, SPI, clock domain synchronization, procedural maze generation, VGA graphics, and collision detection, the project establishes a complete motion-controlled gameplay environment implemented directly on FPGA hardware.

The development process emphasized the importance of modular design and communication between individual hardware components. In particular, the inconsistency between the original collision boundaries and the generated maze demonstrated that independently functioning subsystems must also share a consistent representation of the overall environment. Integrating the generated maze directly into the ball controller resolved this issue, while the addition of automatic level progression extended the functionality of the original implementation.

Through the development and demonstration of GYROBALL, the team applied concepts from Real-Time and Embedded Systems to a practical hardware application. The final design illustrates how VHDL, finite state machines, embedded communication protocols, and real-time digital processing can be combined to produce an interactive system that responds directly to physical user input.

---

## Generative AI Disclosure

ChatGPT was used as a supplementary tool throughout the
development process to assist with:

- Troubleshooting Vivado and FPGA connectivity issues.
- Exploring approaches to collision detection and level regeneration.
- Providing VHDL code suggestions and debugging assistance.
- Clarifying technical concepts and system behavior.
- Organizing and formatting the project documentation.

AI-generated suggestions were reviewed, adapted, integrated,
and tested by the team. The team was responsible for the
system architecture, implementation decisions, hardware
validation, and final functionality of the project.

---

## References

- [Digilent Nexys A7 Reference Manual](https://digilent.com/reference/programmable-logic/nexys-a7/reference-manual)
- [Analog Devices ADXL362 Accelerometer Documentation](https://www.analog.com/en/products/adxl362.html)
- [AMD Vivado Design Suite](https://www.amd.com/en/products/software/adaptive-socs-and-fpgas/vivado.html)
- OpenAI ChatGPT — Development assistance, troubleshooting, code suggestions, and documentation formatting.
- [Maze Generation: Growing Tree algorithm](https://weblog.jamisbuck.org/2011/1/27/maze-generation-growing-tree-algorithm)
---

<p align="center">
  <strong>GYROBALL — Stevens Institute of Technology | Fall 2026</strong>
</p>
