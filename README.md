# GYROBALL

### FPGA-Based Motion-Controlled Maze Game

**Stevens Institute of Technology — Real-Time and Embedded Systems | Fall 2026**

Developed by Savini Amaradiwakara, Marlon Argenal, and Jacoby Blanke.

<p align="center">
<img width="427" alt="GYROBALL project screenshot" src="https://github.com/user-attachments/assets/828f42f2-63e4-4b02-b35a-6602eab6e832" />
</p>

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

## Project Overview

GYROBALL is a motion-controlled maze game implemented in VHDL on the Digilent Nexys A7-100T FPGA. The player tilts the development board to move a virtual ball through a maze displayed on a monitor. The design combines SPI communication, clock domain crossing, finite state machines, procedural maze generation, collision detection, and VGA graphics without requiring a software game engine or external processor.

The maze is generated directly in hardware. Its layout is shared by the graphics and movement subsystems, and reaching the exit requests another maze so gameplay can continue without manually resetting the board.

## Expected Game Behavior

After initialization, the ball starts inside the upper-left cell. Tilting the board controls its movement along the horizontal and vertical axes. The controller checks proposed movements against nearby walls and allows movement along an unobstructed axis even when the other axis is blocked. A directional boundary prevents leftward escape through the starting opening. Crossing the right edge of the bottom-right cell triggers another generation cycle and returns the ball to its starting position.

## Hardware and Software Requirements

### Hardware

- Digilent Nexys A7-100T FPGA board, including its onboard ADXL362 accelerometer.
- USB data/programming cable and a computer capable of running Vivado.
- One display setup: either a VGA-compatible monitor with a VGA cable, or an HDMI-compatible display with a VGA-to-HDMI adapter and the necessary cables and adapter power.
- Board power as required by the selected power configuration.

### Software

- AMD Vivado Design Suite with support for the Artix-7 FPGA.
- Git (optional, for cloning the repository; a ZIP download also works).

The design sources are written in VHDL. The Clocking Wizard is configured within Vivado and is not a separate software installation.

https://github.com/user-attachments/assets/dd03faf6-1d15-4941-b8e8-e5682603fe1b

## System Architecture

The top-level entity connects the sensor interface, maze generator, movement controller, and video subsystem. Sensor readings cross from the accelerometer clock domain into the gameplay domain. The maze generator supplies the same layout to the movement controller and graphics subsystem, while the VGA timing module supplies the current pixel coordinates to the graphics subsystem.

```mermaid
flowchart TD
    OSC[100 MHz oscillator] --> CW[clk_wiz_0]
    CW -->|5 MHz| ACL[acl]
    CW -->|40 MHz| GAME[Gameplay and video clock domain]
    ACL <-->|Byte data and handshake| SPI[spi_master]
    SPI <-->|SPI| SENSOR[ADXL362]
    ACL --> CDC[Sensor clock domain crossing in top]
    CDC --> BALL[ball_controller]
    GAME --> BALL
    GAME --> MAZE[maze_gen]
    GAME --> VGA[vga_sync]
    MAZE -->|maze_flat and maze_done| BALL
    MAZE -->|maze_flat and maze_done| MAP[game_map inside game_graphics]
    BALL -->|Ball position| GFX[game_graphics]
    BALL --> EXIT[Exit detection in top]
    EXIT -->|maze_start| MAZE
    MAZE -->|maze_done| EXIT
    VGA -->|Pixel coordinates| GFX
    VGA -->|Pixel coordinates| MAP
    MAP -->|wall_pixel| GFX
    GFX -->|RGB| VGA
    VGA --> DISPLAY[VGA display]
```

| Module | Responsibility |
|---|---|
| `top.vhdl` | Component integration, clock/reset handling, sensor data transfer and level progression. |
| `acl.vhdl` | Sensor configuration and periodic measurement acquisition. |
| `spi_master.vhdl` | Byte-level SPI transfers. |
| `maze_gen.vhdl` | Pseudorandom maze construction. |
| `ball_controller.vhdl` | Motion, velocity and collision evaluation. |
| `game_map.vhdl` | Determines whether a pixel belongs to a maze wall. |
| `game_graphics.vhdl` | Instantiates `game_map` and selects pixel colors. |
| `vga_sync.vhdl` | Pixel counters, synchronization and video blanking. |
| `game.xdc` | Board pin assignments and constraints. |
| `clk_wiz_0` | Derived clock generation. |

## Clock Configuration

| Clock | Frequency | Purpose |
|---|---:|---|
| Board oscillator | 100 MHz | Clocking Wizard input |
| `pixel_clk` | 40 MHz | Maze generation, movement and video timing |
| `clk_5mhz` | 5 MHz | Accelerometer controller and SPI master logic |

The SPI serial clock is derived by the SPI master and should not be confused with its 5 MHz operating clock. The top-level reset logic holds the sensor and gameplay domains in reset while the Clocking Wizard is unlocked or the active-low CPU reset is asserted. Reset release is synchronized separately in each domain.

When `acl_valid` is asserted, the top-level logic stores the X and Y measurements and toggles `acl_toggle`. A two-stage synchronizer transfers this toggle into the pixel clock domain. Detection of a changed toggle causes the receiving logic to capture the held measurements and produce `game_acl_valid`. This is a bundled-data transfer with a synchronized event indicator, not independent synchronization of every measurement bit.

## System Inputs and Outputs

### Functional inputs

| Input | Description |
|---|---|
| `clk_100mhz` | Onboard oscillator. |
| `cpu_reset_n` | Active-low reset input. |
| ADXL362 accelerometer | Motion measurements received through `acl_miso`. |

The `acl_int` ports are declared and connected in the design but are not used to initiate measurement acquisition.

### Physical outputs

| Output | Description |
|---|---|
| `vga_red`, `vga_green`, `vga_blue` | Four bits per color channel. |
| `vga_hsync`, `vga_vsync` | Display synchronization. |
| `acl_mosi`, `acl_sclk`, `acl_csn` | Sensor command/data, serial clock and active-low chip select. |
| `led` | Onboard acceleration-related diagnostic output. |

### Internal data and clock signals

| Signal | Description |
|---|---|
| `maze_flat` | 576-bit maze layout. |
| `ball_x`, `ball_y` | Ball center coordinates. |
| `acl_x`, `acl_y`, `acl_z` | 12-bit acceleration measurements. |
| `game_acl_x`, `game_acl_y` | Measurements transferred into the gameplay domain. |
| `pixel_row`, `pixel_col` | Current video coordinates. |
| `pixel_clk`, `clk_5mhz` | Derived operating clocks. |

### Control and status signals

| Signal | Description |
|---|---|
| `locked` | Clocking Wizard lock status. |
| `rst_5`, `rst_pixel` | Reset signals for the two operating domains. |
| `acl_valid` | New sensor measurement available. |
| `acl_toggle` | Sensor update event indicator for clock domain crossing. |
| `game_acl_valid` | New measurement available to gameplay logic. |
| `maze_start` | High enables generation; lowering it after completion requests another cycle. |
| `maze_done` | High indicates a completed maze. |
| `start` | Starts an SPI byte transfer when idle. |
| `busy` | SPI transfer in progress. |
| `done` | SPI byte transfer completed; received data is valid. |
| `cs_hold` | Keeps chip select asserted between bytes of a transaction. |

The last four signals describe the local SPI interface inside `acl`, rather than additional external board pins.

## Accelerometer and SPI Communication

The onboard ADXL362 measures acceleration along three axes. When the board is tilted, the components of gravity measured along its axes change. GYROBALL uses X and Y measurements for movement; Z is acquired but is not used by the ball controller. The sensor is an accelerometer, not a gyroscope, despite the project name.

The `acl` controller configures the sensor and periodically reads its measurement registers. It does not depend on accelerometer interrupts. The `spi_master` implements Mode 0 (CPOL = 0, CPHA = 0), MSB-first, eight-bit transfers.

| SPI signal | Direction relative to FPGA | Purpose |
|---|---|---|
| MOSI | Output | Commands and transmitted data |
| MISO | Input | Returned sensor data |
| SCLK | Output | Serial timing |
| CS | Output | Active-low device selection |

The controller initiates individual byte transfers with `start` and uses `busy` and `done` to coordinate its state machine. Multi-byte operations use `cs_hold` to keep the sensor selected until the final byte finishes.

## Maze Generation

The maze generator implements a randomized Growing Tree algorithm. It begins with closed cells, selects a starting cell, and maintains a list of active cells. It chooses an active cell pseudorandomly, shuffles the four directions using a Fisher–Yates-style shuffle, and searches for an unvisited neighbor. A successful connection opens the corresponding passage bits in both cells and adds the neighbor to the active list. Cells with no available neighbors are removed. Generation ends when the active list is empty.

A 32-bit linear feedback shift register (LFSR) supplies the pseudorandom values. Its initial seed is `x"ACE1ACE1"`. The LFSR state advances during generation and is not reinitialized for every level. A system reset restores the fixed seed, so the sequence is deterministic; successive levels are not guaranteed to be unique.

### Maze representation

The grid contains 12 rows and 12 columns, or 144 cells. Four bits per cell produce a 576-bit layout bus.

```vhdl
maze_flat : std_logic_vector(575 downto 0);
idx := 4 * (cy * MAZE_COLS + cx);
```

Here, `cx` and `cy` are zero-based cell coordinates. Each cell uses the following encoding:

| Bit | Direction |
|---|---|
| `idx` | North |
| `idx + 1` | South |
| `idx + 2` | East |
| `idx + 3` | West |

A bit value of `0` means a closed wall; `1` means an open passage. Interior passages are updated on both sides of the shared cell boundary. The entrance and exit are handled as exceptions by the rendering and collision logic.

### Maze generation FSM

| State | Operation |
|---|---|
| `IDLE` | Wait for `start` to be high. |
| `INITIALIZE` | Clear the cell array and active count. |
| `START_CELL` | Choose an initial active cell. |
| `SELECT_CELL` | Select an active cell or finish if none remain. |
| `SHUFFLE_DIRECTIONS` | Randomize the order of candidate directions. |
| `CHECK_DIRECTION` | Check boundaries and neighbor availability. |
| `CARVE_PASSAGE` | Open a passage and add the neighbor. |
| `REMOVE_CELL` | Remove an exhausted active cell. |
| `FINISHED` | Assert `done` and wait for `start` to go low. |

## VGA Graphics and Rendering

The VGA subsystem produces an 800 × 600 active image. With a 40 MHz pixel clock and totals of 1056 pixels per line and 628 lines per frame, the nominal refresh rate is approximately 60.3 Hz. The implementation drives active-low horizontal and vertical sync pulses. RGB outputs are blanked outside the visible area.

| Timing parameter | Horizontal | Vertical |
|---|---:|---:|
| Active area | 800 | 600 |
| Front porch | 40 | 1 |
| Sync width | 128 | 4 |
| Back porch | 88 | 23 |
| Total | 1056 | 628 |

### Maze rendering

`game_map` translates the current pixel coordinates into a cell index and local coordinates within that cell. It checks the appropriate passage bits and determines whether the pixel falls within a wall rectangle. The maze is drawn only when `maze_done` is high.

| Geometry | Value |
|---|---:|
| Maze origin | (40, 36) pixels |
| Cell width | 60 pixels |
| Cell height | 44 pixels |
| Wall thickness | 8 pixels |
| Maze extent | 720 × 528 pixels |

North and west walls represent shared interior boundaries. South and east walls are additionally drawn along the outside bottom and right edges. The west wall of cell (0, 0) and east wall of cell (11, 11) are omitted to form the visible entrance and exit.

### Ball and pixel colors

`game_graphics` instantiates `game_map` and combines its `wall_pixel` result with the ball position. The ball has a radius of eight pixels. A pixel belongs to the ball when its squared distance from the center is no greater than the squared radius:

```text
(pixel_x - ball_x)^2 + (pixel_y - ball_y)^2 <= radius^2
```

The renderer prioritizes the red ball, then dark gray walls, then a white background. The ball is not explicitly hidden by `maze_done` in the graphics module; the maze walls are suppressed during generation. Pixel colors are computed directly from coordinates and game state rather than retrieved from a stored framebuffer.

## Ball Movement and Gameplay Mechanics

The ball controller receives signed X and Y acceleration readings. It applies a dead zone around zero to avoid unwanted movement from small measurements. Outside the dead zone, the controller applies a fixed acceleration in the corresponding direction rather than a continuously proportional acceleration. Velocity accumulates over updates, is limited, and is reduced through friction when no acceleration is applied.

The movement state machine separates waiting for an update from horizontal and vertical movement. Candidate positions are evaluated in individual pixel steps, helping prevent the ball from skipping across thin walls. If movement along one axis is blocked, the other axis can still be evaluated, producing wall sliding.

## Implementation and Major Modifications

### Dynamic collision detection

The initial gameplay implementation used fixed collision obstacles that did not correspond to the generated maze. The revised controller receives `maze_flat` and uses the same cell geometry and passage encoding as the renderer. This makes collision evaluation depend on the current layout rather than a predetermined list of walls.

### Neighboring cell evaluation

The controller constructs a bounding box around the candidate ball center using its radius. The upper-left portion of this box is used to locate a starting cell, and a bounded 2 × 2 neighborhood is examined for relevant wall rectangles. North and west walls are checked for interior cells, with additional checks for the outside south and east boundaries. This limits the number of candidate cells examined per collision evaluation without requiring a scan of all 144 cells. No measured resource or timing savings are claimed.

### Radius-based collision detection

The ball is treated as a circle rather than a single point. For a wall rectangle, the closest point to the candidate ball center is determined by restricting the center coordinates to the rectangle's bounds. The squared distance between the center and that point is compared with the squared ball radius. This avoids requiring a square-root calculation and accounts for collisions near wall corners as well as along their edges.

### One-way entrance

The ball starts at (60, 56), inside the first cell. The entrance remains visually open, but the controller rejects leftward candidate movement near the west edge of that cell. This is a directional position check, not a stored entrance flag or a separate physical wall. There is no entrance flag to reset between levels.

### Continuous level generation

Exit detection is performed in `top.vhdl`, not in the maze generator or ball controller. The top-level logic stores the previous horizontal ball position and checks for a crossing of the exit boundary while the ball is within the bottom-right exit's vertical range.

```vhdl
if previous_ball_x < EXIT_X and
   to_integer(unsigned(ball_x)) >= EXIT_X and
   to_integer(unsigned(ball_y)) >= EXIT_Y_MIN and
   to_integer(unsigned(ball_y)) <= EXIT_Y_MAX then
    maze_start <= '0';
end if;
```

The exit constants are `EXIT_X = 760`, `EXIT_Y_MIN = 520`, and `EXIT_Y_MAX = 563`. The check uses the ball center. When the crossing occurs, `maze_start` is lowered. The maze generator acknowledges this by deasserting `maze_done` and returning to `IDLE`. The top-level logic then raises `maze_start` to begin the next generation cycle. While the maze is unavailable, the ball controller returns the ball to its initial state. This handshake allows repeated level generation without resetting the entire FPGA.

## Game Flow

```mermaid
flowchart TD
    A[System initialization] --> B[Generate maze]
    B --> C{maze_done high?}
    C -->|No| B
    C -->|Yes| D[Gameplay from starting position]
    D --> E[Receive acceleration update]
    E --> F[Update velocity and evaluate candidate movement]
    F --> G[Apply permitted movement]
    G --> H{Exit crossed?}
    H -->|No| D
    H -->|Yes| I[Lower maze_start]
    I --> J[Generator clears maze_done]
    J --> K[Raise maze_start and reset ball state]
    K --> B
```

## Running the Project in Vivado

1. Clone the repository or download it as a ZIP archive.

   ```bash
   git clone https://github.com/xXMarlonArgenalXx/GYROBALL.git
   ```

2. Create an RTL project targeting the Nexys A7-100T (Artix-7 XC7A100T device).
3. Add the eight VHDL files listed in the module overview from `gyro_ball.srcs/sources_1/new/`. Set `top` as the top-level entity.
4. Add the supplied `game.xdc` constraints file.
5. Import the supplied Clocking Wizard configuration if compatible with the installed Vivado version, or create `clk_wiz_0` through the IP Catalog. Configure a 100 MHz input, `clk_out1` at 40 MHz, and `clk_out2` at 5 MHz. Enable the active-high `reset` and `locked` ports expected by `top.vhdl`, and generate the IP output products.
6. Run synthesis, implementation, and bitstream generation. Review errors and timing reports before programming.
7. Connect the board using a USB data cable. Connect either the VGA monitor or the HDMI display through the appropriate VGA-to-HDMI adapter. Supply adapter power if required.
8. Open Hardware Manager, select Open Target and Auto Connect, then program the detected FPGA using the generated bitstream.
9. Once the maze appears, tilt the board to control the ball.

## Testing and Demonstration

The project was demonstrated on the Nexys A7 with a connected display. The following table documents functional checks and their expected behavior. Individual recorded pass/fail results are not supplied here; the table should not be interpreted as a complete validation report.

| Functional check | Expected behavior |
|---|---|
| Sensor response | Tilting the board changes ball movement. |
| VGA output | Maze and ball appear on the display. |
| Maze generation | A completed layout is produced. |
| Wall collision | Candidate movement into walls is rejected. |
| Wall sliding | Unobstructed axis movement remains possible. |
| Entrance | Leftward escape through the starting opening is blocked. |
| Exit crossing | Crossing the specified exit requests a new maze. |
| Regeneration | Maze generation restarts and the ball returns to its starting state. |
| CPU reset | Sensor and gameplay initialization restart. |

[Gameplay demonstration](https://github.com/user-attachments/assets/dd03faf6-1d15-4941-b8e8-e5682603fe1b)

## Challenges Encountered and Solutions

### Gameplay and collision detection

The original fixed obstacles did not match the procedurally generated walls. Sharing the maze bus with the movement controller and using circle-rectangle collision checks addressed this mismatch. Independent axis evaluation preserved sliding movement along walls, and a directional boundary handled the starting opening.

### Continuous level progression

A constant generator start signal was insufficient to restart a completed maze. The top-level exit detector and start/done handshake were introduced to coordinate successive generation cycles and reset the ball state while the next maze was being constructed.

### Clock configuration and integration

The sensor and video subsystems required different operating frequencies. The Clocking Wizard, separate reset synchronizers, and toggle-based sensor transfer provided a way to connect the two domains. Component declarations and port mappings also had to agree with the generated IP and design sources.

### FPGA and display connectivity

During development, USB recognition problems prevented programming the board. Replacing the programming cable resolved the reported connection issue. The HDMI display setup also required attention to the VGA-to-HDMI adapter's power and cable connections. These problems illustrated the importance of checking the physical setup alongside the HDL design.

## Development Timeline

| Phase | Main activities |
|---|---|
| Initial subsystems | Sensor communication, VGA timing and maze generation. |
| Graphics and integration | Maze rendering, ball graphics, clocking and module connections. |
| Gameplay development | Movement, velocity and initial collision boundaries. |
| Gameplay revisions | Dynamic collisions, radius-based checks and wall sliding. |
| Level progression | Directional entrance boundary and automatic regeneration. |
| Final integration | Hardware troubleshooting, programming and demonstration. |
| Documentation | Technical explanations, diagrams and repository organization. |

## Team Contributions

### Savini Amaradiwakara — Maze Generation and VGA Graphics

- Growing Tree maze generation and LFSR-based pseudorandom selection.
- Maze generation state machine and layout representation.
- Maze rendering, ball graphics and VGA synchronization.

### Marlon Argenal — Gameplay Mechanics and Level Progression

- Replacement of fixed collision obstacles with dynamic maze-based collision logic.
- Radius-based collision evaluation and neighboring cell checks.
- Adaptation of independent axis movement for wall sliding.
- Directional entrance boundary, exit detection and automatic level regeneration.

### Jacoby Blanke — Accelerometer and SPI Communication

- SPI master and accelerometer controller implementation.
- Sensor initialization and register communication.
- Acquisition of X, Y and Z acceleration measurements for the integrated design.

## Future Improvements

Possible extensions include scoring, timers, adjustable difficulty, variable maze dimensions, and additional visual feedback. Sensor filtering and proportional acceleration could improve movement behavior. Further engineering work could include automated collision and maze-generation testbenches, clock domain crossing verification, and synthesis-based comparisons of resource utilization and timing. A configurable random seed could also vary the maze sequence across system resets.

## Conclusion

GYROBALL combines sensor communication, digital control, procedural generation, movement calculations, and video output in an FPGA-based game. One of the main lessons from development was that independently designed modules must agree on shared data representations. Connecting the generated maze to both the graphics and collision logic allowed the visible environment to become the actual gameplay environment. Automatic regeneration extended this design into a game that can continue across multiple levels.

## Generative AI Disclosure

ChatGPT was used as a supplementary tool during development for troubleshooting Vivado and hardware connectivity, exploring collision detection and level regeneration, providing VHDL suggestions and debugging assistance, explaining technical concepts, and organizing project documentation. AI assistance was also used to review and revise this README against the source code. The team remains responsible for reviewing the suggestions, implementation decisions, hardware validation, and final project functionality.

## References

- [Digilent Nexys A7 Reference Manual](https://digilent.com/reference/programmable-logic/nexys-a7/reference-manual)
- [Analog Devices ADXL362 documentation](https://www.analog.com/en/products/adxl362.html)
- [AMD Vivado Design Suite](https://www.amd.com/en/products/software/adaptive-socs-and-fpgas/vivado.html)
- [Growing Tree maze generation algorithm](https://weblog.jamisbuck.org/2011/1/27/maze-generation-growing-tree-algorithm)
- OpenAI ChatGPT — development assistance, troubleshooting, code suggestions and documentation review.

---

<p align="center"><strong>GYROBALL — Stevens Institute of Technology | Fall 2026</strong></p>

