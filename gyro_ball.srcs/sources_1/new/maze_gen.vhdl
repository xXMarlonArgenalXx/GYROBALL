LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.NUMERIC_STD.ALL;

ENTITY maze_gen IS
    PORT (
        clk       : IN  STD_LOGIC;
        reset_n   : IN  STD_LOGIC;
        start     : IN  STD_LOGIC;
        done      : OUT STD_LOGIC;
        maze_flat : OUT STD_LOGIC_VECTOR(575 DOWNTO 0)
    );
END maze_gen;


ARCHITECTURE Behavioral OF maze_gen IS
    CONSTANT MAZE_WIDTH  : INTEGER := 12;
    CONSTANT MAZE_HEIGHT : INTEGER := 12;
    CONSTANT NUM_CELLS   : INTEGER := 144;
    CONSTANT NORTH : INTEGER := 0;
    CONSTANT SOUTH : INTEGER := 1;
    CONSTANT EAST  : INTEGER := 2;
    CONSTANT WEST  : INTEGER := 3;
    
    TYPE cell_array_t IS ARRAY (0 TO NUM_CELLS-1)
        OF STD_LOGIC_VECTOR(3 DOWNTO 0);

    SIGNAL maze : cell_array_t := (OTHERS => "0000");

    -- Active cell list
    TYPE active_array_t IS ARRAY (0 TO NUM_CELLS-1)
        OF INTEGER RANGE 0 TO NUM_CELLS-1;

    SIGNAL active_cells : active_array_t;

    SIGNAL active_count : INTEGER RANGE 0 TO NUM_CELLS := 0;

    -- Direction shuffle array
    TYPE direction_array_t IS ARRAY (0 TO 3)
        OF INTEGER RANGE 0 TO 3;

    SIGNAL directions : direction_array_t;

    -- FSM states
    TYPE state_type IS (
        IDLE,
        INITIALIZE,
        START_CELL,
        SELECT_CELL,
        SHUFFLE_DIRECTIONS,
        CHECK_DIRECTION,
        CARVE_PASSAGE,
        REMOVE_CELL,
        FINISHED
    );

    SIGNAL state : state_type := IDLE;

    -- Algorithm variables
    SIGNAL selected_cell : INTEGER RANGE 0 TO NUM_CELLS-1 := 0;
    SIGNAL selected_slot : INTEGER RANGE 0 TO NUM_CELLS-1 := 0;
    SIGNAL neighbor_cell : INTEGER RANGE 0 TO NUM_CELLS-1 := 0;

    SIGNAL direction_index : INTEGER RANGE 0 TO 3 := 0;
    SIGNAL shuffle_index   : INTEGER RANGE 1 TO 3 := 3;

    -- 32-bit pseudorandom number generator
    SIGNAL lfsr_reg : STD_LOGIC_VECTOR(31 DOWNTO 0)
        := x"ACE1ACE1";

    -- LFSR next-state function
    FUNCTION next_lfsr(
        lfsr : STD_LOGIC_VECTOR(31 DOWNTO 0)
    ) RETURN STD_LOGIC_VECTOR IS

        VARIABLE feedback : STD_LOGIC;

    BEGIN

        feedback := lfsr(31) XOR lfsr(21)
                    XOR lfsr(1) XOR lfsr(0);

        RETURN lfsr(30 DOWNTO 0) & feedback;

    END FUNCTION;

BEGIN

    ----------------------------------------------------------------
    -- Export internal maze as a flattened 576-bit output bus
    ----------------------------------------------------------------

    maze_output : FOR i IN 0 TO NUM_CELLS-1 GENERATE

        maze_flat((i*4)+3 DOWNTO i*4) <= maze(i);

    END GENERATE;


    ----------------------------------------------------------------
    -- Growing Tree maze generation FSM
    ----------------------------------------------------------------

    maze_process : PROCESS(clk)

        VARIABLE random_value : INTEGER;
        VARIABLE j             : INTEGER;
        VARIABLE temp          : INTEGER;

        VARIABLE cell_x        : INTEGER;
        VARIABLE cell_y        : INTEGER;

        VARIABLE neighbor_x    : INTEGER;
        VARIABLE neighbor_y    : INTEGER;

        VARIABLE neighbor_idx  : INTEGER;
        VARIABLE last_index    : INTEGER;

        VARIABLE current_dir   : INTEGER;

    BEGIN

        IF rising_edge(clk) THEN

            IF reset_n = '0' THEN

                state <= IDLE;

                maze <= (OTHERS => "0000");

                active_count <= 0;

                selected_cell <= 0;
                selected_slot <= 0;
                neighbor_cell <= 0;

                direction_index <= 0;
                shuffle_index <= 3;

                lfsr_reg <= x"ACE1ACE1";

                done <= '0';

            ELSE

                CASE state IS

                    ------------------------------------------------
                    -- Wait for start signal
                    ------------------------------------------------

                    WHEN IDLE =>

                        done <= '0';

                        IF start = '1' THEN
                            state <= INITIALIZE;
                        END IF;


                    ------------------------------------------------
                    -- Clear all maze cells
                    ------------------------------------------------

                    WHEN INITIALIZE =>

                        FOR i IN 0 TO NUM_CELLS-1 LOOP
                            maze(i) <= "0000";
                        END LOOP;

                        active_count <= 0;

                        state <= START_CELL;


                    ------------------------------------------------
                    -- Choose random starting cell
                    ------------------------------------------------

                    WHEN START_CELL =>

                        random_value :=
                            TO_INTEGER(UNSIGNED(lfsr_reg(15 DOWNTO 0)))
                            MOD NUM_CELLS;

                        lfsr_reg <= next_lfsr(lfsr_reg);

                        active_cells(0) <= random_value;

                        active_count <= 1;

                        state <= SELECT_CELL;


                    ------------------------------------------------
                    -- Select an active cell randomly
                    ------------------------------------------------

                    WHEN SELECT_CELL =>

                        IF active_count = 0 THEN

                            state <= FINISHED;

                        ELSE

                            random_value :=
                                TO_INTEGER(UNSIGNED(lfsr_reg(15 DOWNTO 0)))
                                MOD active_count;

                            lfsr_reg <= next_lfsr(lfsr_reg);

                            selected_slot <= random_value;

                            selected_cell <= active_cells(random_value);

                            -- Reset direction ordering
                            directions(0) <= NORTH;
                            directions(1) <= SOUTH;
                            directions(2) <= EAST;
                            directions(3) <= WEST;

                            -- Start Fisher-Yates shuffle
                            shuffle_index <= 3;

                            state <= SHUFFLE_DIRECTIONS;

                        END IF;


                    ------------------------------------------------
                    -- Randomize the four directions
                    -- Fisher-Yates shuffle
                    ------------------------------------------------

                    WHEN SHUFFLE_DIRECTIONS =>

                        random_value :=
                            TO_INTEGER(UNSIGNED(lfsr_reg(15 DOWNTO 0)));

                        lfsr_reg <= next_lfsr(lfsr_reg);

                        j := random_value MOD (shuffle_index + 1);

                        temp := directions(shuffle_index);

                        directions(shuffle_index) <= directions(j);

                        directions(j) <= temp;

                        IF shuffle_index = 1 THEN

                            direction_index <= 0;

                            state <= CHECK_DIRECTION;

                        ELSE

                            shuffle_index <= shuffle_index - 1;

                        END IF;


                    ------------------------------------------------
                    -- Check neighboring cells
                    ------------------------------------------------

                    WHEN CHECK_DIRECTION =>

                        cell_x := selected_cell MOD MAZE_WIDTH;

                        cell_y := selected_cell / MAZE_WIDTH;

                        current_dir := directions(direction_index);

                        neighbor_x := cell_x;
                        neighbor_y := cell_y;

                        CASE current_dir IS

                            WHEN NORTH =>
                                neighbor_y := cell_y - 1;

                            WHEN SOUTH =>
                                neighbor_y := cell_y + 1;

                            WHEN EAST =>
                                neighbor_x := cell_x + 1;

                            WHEN WEST =>
                                neighbor_x := cell_x - 1;

                            WHEN OTHERS =>
                                NULL;

                        END CASE;

                        -- Check maze boundaries

                        IF neighbor_x >= 0 AND
                           neighbor_x < MAZE_WIDTH AND
                           neighbor_y >= 0 AND
                           neighbor_y < MAZE_HEIGHT THEN

                            neighbor_idx :=
                                neighbor_y * MAZE_WIDTH + neighbor_x;

                            -- A zero-valued cell is unvisited
                            IF maze(neighbor_idx) = "0000" THEN

                                neighbor_cell <= neighbor_idx;

                                state <= CARVE_PASSAGE;

                            ELSE

                                IF direction_index = 3 THEN

                                    state <= REMOVE_CELL;

                                ELSE

                                    direction_index <= direction_index + 1;

                                END IF;

                            END IF;

                        ELSE

                            -- Direction is outside maze boundaries

                            IF direction_index = 3 THEN

                                state <= REMOVE_CELL;

                            ELSE

                                direction_index <= direction_index + 1;

                            END IF;

                        END IF;


                    ------------------------------------------------
                    -- Carve passage between adjacent cells
                    ------------------------------------------------

                    WHEN CARVE_PASSAGE =>

                        CASE directions(direction_index) IS

                            WHEN NORTH =>

                                maze(selected_cell) <=
                                    maze(selected_cell) OR "0001";

                                maze(neighbor_cell) <=
                                    maze(neighbor_cell) OR "0010";


                            WHEN SOUTH =>

                                maze(selected_cell) <=
                                    maze(selected_cell) OR "0010";

                                maze(neighbor_cell) <=
                                    maze(neighbor_cell) OR "0001";


                            WHEN EAST =>

                                maze(selected_cell) <=
                                    maze(selected_cell) OR "0100";

                                maze(neighbor_cell) <=
                                    maze(neighbor_cell) OR "1000";


                            WHEN WEST =>

                                maze(selected_cell) <=
                                    maze(selected_cell) OR "1000";

                                maze(neighbor_cell) <=
                                    maze(neighbor_cell) OR "0100";


                            WHEN OTHERS =>
                                NULL;

                        END CASE;

                        -- Add newly visited cell to active list

                        active_cells(active_count) <= neighbor_cell;

                        active_count <= active_count + 1;

                        -- Select another active cell

                        state <= SELECT_CELL;


                    ------------------------------------------------
                    -- Remove cell with no unvisited neighbors
                    ------------------------------------------------

                    WHEN REMOVE_CELL =>

                        last_index := active_count - 1;

                        -- Replace selected entry with final entry
                        IF selected_slot /= last_index THEN

                            active_cells(selected_slot) <=
                                active_cells(last_index);

                        END IF;

                        active_count <= last_index;

                        IF last_index = 0 THEN

                            state <= FINISHED;

                        ELSE

                            state <= SELECT_CELL;

                        END IF;


                    ------------------------------------------------
                    -- Maze generation complete
                    ------------------------------------------------

                    WHEN FINISHED =>

                        done <= '1';

                        -- Wait for start to return low
                        IF start = '0' THEN

                            done <= '0';

                            state <= IDLE;

                        END IF;


                END CASE;

            END IF;

        END IF;

    END PROCESS;

END Behavioral;
