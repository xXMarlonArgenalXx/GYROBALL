LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.NUMERIC_STD.ALL;

ENTITY ball_controller IS
    PORT (
        pixel_clk : IN STD_LOGIC;
        reset     : IN STD_LOGIC;
        acl_valid : IN STD_LOGIC;
        acl_x     : IN STD_LOGIC_VECTOR(11 DOWNTO 0);
        acl_y     : IN STD_LOGIC_VECTOR(11 DOWNTO 0);
        maze_flat : IN STD_LOGIC_VECTOR(575 DOWNTO 0);
        maze_done : IN STD_LOGIC;
        ball_x    : OUT STD_LOGIC_VECTOR(10 DOWNTO 0);
        ball_y    : OUT STD_LOGIC_VECTOR(10 DOWNTO 0)
    );
END ball_controller;

ARCHITECTURE Behavioral OF ball_controller IS

    --maze configuration----------------------------------------

    CONSTANT MAZE_X         : INTEGER := 40;
    CONSTANT MAZE_Y         : INTEGER := 36;
    CONSTANT CELL_WIDTH     : INTEGER := 60;
    CONSTANT CELL_HEIGHT    : INTEGER := 44;
    CONSTANT WALL_THICKNESS : INTEGER := 8;
    CONSTANT MAZE_COLS      : INTEGER := 12;
    CONSTANT MAZE_ROWS      : INTEGER := 12;
    CONSTANT BALL_RADIUS    : INTEGER := 8;

    SUBTYPE maze_bits IS STD_LOGIC_VECTOR(575 DOWNTO 0);

    --wall collision detection

    FUNCTION hits_wall(
        x, y, radius : INTEGER;
        maze : maze_bits
    ) RETURN BOOLEAN IS

        VARIABLE l, r, t, b : INTEGER;
        VARIABLE cx0, cy0 : INTEGER;
        VARIABLE cx, cy : INTEGER;
        VARIABLE ox, oy : INTEGER;
        VARIABLE idx : INTEGER;

        FUNCTION overlaps(
            x1, y1, x2, y2 : INTEGER
        ) RETURN BOOLEAN IS

            VARIABLE dx, dy : INTEGER;

        BEGIN

            dx := 0;
            dy := 0;

            IF x < x1 THEN
                dx := x1 - x;
            ELSIF x > x2 THEN
                dx := x - x2;
            END IF;

            IF y < y1 THEN
                dy := y1 - y;
            ELSIF y > y2 THEN
                dy := y - y2;
            END IF;

            IF dx > radius OR dy > radius THEN
                RETURN FALSE;
            END IF;

            RETURN dx*dx + dy*dy <= radius*radius;

        END FUNCTION;

    BEGIN

        -- Calculate ball boundaries
        l := x - radius;
        r := x + radius;
        t := y - radius;
        b := y + radius;

        -- when ball is completely out of the maze
        IF r < MAZE_X OR
           b < MAZE_Y OR
           l >= MAZE_X + MAZE_COLS * CELL_WIDTH OR
           t >= MAZE_Y + MAZE_ROWS * CELL_HEIGHT THEN

            RETURN FALSE;

        END IF;

        IF l < MAZE_X THEN
            l := MAZE_X;
        END IF;

        IF t < MAZE_Y THEN
            t := MAZE_Y;
        END IF;

        --determine starting maze column
        cx0 := 0;

        FOR k IN 1 TO MAZE_COLS - 1 LOOP

            IF l >= MAZE_X + k * CELL_WIDTH THEN
                cx0 := k;
            END IF;

        END LOOP;

        -- determine starting maze row
        cy0 := 0;

        FOR k IN 1 TO MAZE_ROWS - 1 LOOP

            IF t >= MAZE_Y + k * CELL_HEIGHT THEN
                cy0 := k;
            END IF;

        END LOOP;

        -- check neighbouring cells
        FOR j IN 0 TO 1 LOOP

            FOR i IN 0 TO 1 LOOP

                cx := cx0 + i;
                cy := cy0 + j;

                ox := MAZE_X + cx * CELL_WIDTH;
                oy := MAZE_Y + cy * CELL_HEIGHT;

                IF cx < MAZE_COLS AND
                   cy < MAZE_ROWS AND
                   ox <= r AND
                   oy <= b THEN

                    idx := 4 * (cy * MAZE_COLS + cx);

                    -- North
                    IF maze(idx) = '0' AND
                       overlaps(
                           ox,
                           oy,
                           ox + CELL_WIDTH - 1,
                           oy + WALL_THICKNESS - 1
                       ) THEN

                        RETURN TRUE;

                    END IF;

                    -- West
                    -- Leave entrance visually open
                    IF maze(idx + 3) = '0' AND
                       NOT (cx = 0 AND cy = 0) AND
                       overlaps(
                           ox,
                           oy,
                           ox + WALL_THICKNESS - 1,
                           oy + CELL_HEIGHT - 1
                       ) THEN

                        RETURN TRUE;

                    END IF;

                    -- South
                    IF cy = MAZE_ROWS - 1 AND
                       maze(idx + 1) = '0' AND
                       overlaps(
                           ox,
                           oy + CELL_HEIGHT - WALL_THICKNESS,
                           ox + CELL_WIDTH - 1,
                           oy + CELL_HEIGHT - 1
                       ) THEN

                        RETURN TRUE;

                    END IF;

                    -- East
                    -- Leave bottom-right exit open
                    IF cx = MAZE_COLS - 1 AND
                       cy /= MAZE_ROWS - 1 AND
                       maze(idx + 2) = '0' AND
                       overlaps(
                           ox + CELL_WIDTH - WALL_THICKNESS,
                           oy,
                           ox + CELL_WIDTH - 1,
                           oy + CELL_HEIGHT - 1
                       ) THEN

                        RETURN TRUE;

                    END IF;

                END IF;

            END LOOP;

        END LOOP;

        RETURN FALSE;

    END FUNCTION;

    
    -- ball configuration -----------------------------------------
 

    CONSTANT SCREEN_WIDTH  : INTEGER := 800;
    CONSTANT SCREEN_HEIGHT : INTEGER := 600;

    -- Spawn ball in the upper-left corner
    CONSTANT CENTER_X : INTEGER := 60;
    CONSTANT CENTER_Y : INTEGER := 56;

    CONSTANT DEAD_ZONE : INTEGER := 150;
    CONSTANT MAX_ACCEL : INTEGER := 1;
    CONSTANT MAX_VEL   : INTEGER := 4;

    SIGNAL pos_x : INTEGER RANGE 0 TO SCREEN_WIDTH - 1
        := CENTER_X;

    SIGNAL pos_y : INTEGER RANGE 0 TO SCREEN_HEIGHT - 1
        := CENTER_Y;

    SIGNAL vel_x : INTEGER RANGE -MAX_VEL TO MAX_VEL
        := 0;

    SIGNAL vel_y : INTEGER RANGE -MAX_VEL TO MAX_VEL
        := 0;

    -- movement state machine

    TYPE motion_state IS (
        idle,
        move_x,
        move_y
    );

    SIGNAL state : motion_state := idle;

    SIGNAL remaining_x : INTEGER RANGE -MAX_VEL TO MAX_VEL
        := 0;

    SIGNAL remaining_y : INTEGER RANGE -MAX_VEL TO MAX_VEL
        := 0;

    SIGNAL candidate_x : INTEGER RANGE -1 TO SCREEN_WIDTH;
    SIGNAL candidate_y : INTEGER RANGE -1 TO SCREEN_HEIGHT;

    SIGNAL blocked : BOOLEAN;

BEGIN

    -- calculate next pixel pos

    candidate_x <=
        pos_x + 1 WHEN state = move_x AND remaining_x > 0 ELSE
        pos_x - 1 WHEN state = move_x AND remaining_x < 0 ELSE
        pos_x;

    candidate_y <=
        pos_y + 1 WHEN state = move_y AND remaining_y > 0 ELSE
        pos_y - 1 WHEN state = move_y AND remaining_y < 0 ELSE
        pos_y;

    -- wall collision & one-way entrance

    blocked <=

        -- check walls
        hits_wall(
            candidate_x,
            candidate_y,
            BALL_RADIUS,
            maze_flat
        ) OR

        -- One-way entrance
        -- prevents players from escaping thru the left
        (
            candidate_x < MAZE_X + BALL_RADIUS AND
            candidate_x < pos_x AND
            candidate_y >= MAZE_Y AND
            candidate_y < MAZE_Y + CELL_HEIGHT
        ) OR

        -- Screen boundaries
        candidate_x < BALL_RADIUS OR
        candidate_x > SCREEN_WIDTH - 1 - BALL_RADIUS OR
        candidate_y < BALL_RADIUS OR
        candidate_y > SCREEN_HEIGHT - 1 - BALL_RADIUS;

    -- ball movment process------------------------------------------------

    ball_pr : PROCESS(pixel_clk)

        VARIABLE x_reading : INTEGER;
        VARIABLE y_reading : INTEGER;

        VARIABLE next_accel_x : INTEGER;
        VARIABLE next_accel_y : INTEGER;

        VARIABLE next_vel_x : INTEGER;
        VARIABLE next_vel_y : INTEGER;

    BEGIN

        IF rising_edge(pixel_clk) THEN

            --reset ball for each level -----------------

            IF reset = '1' OR maze_done /= '1' THEN

                pos_x <= CENTER_X;
                pos_y <= CENTER_Y;

                vel_x <= 0;
                vel_y <= 0;

                remaining_x <= 0;
                remaining_y <= 0;

                state <= idle;

            -- read accelerometer

            ELSIF state = idle AND acl_valid = '1' THEN

                x_reading := TO_INTEGER(SIGNED(acl_x));
                y_reading := TO_INTEGER(SIGNED(acl_y));

                -- horizontal acceleration
                IF x_reading > DEAD_ZONE THEN

                    next_accel_x := MAX_ACCEL;

                ELSIF x_reading < -DEAD_ZONE THEN

                    next_accel_x := -MAX_ACCEL;

                ELSE

                    next_accel_x := 0;

                END IF;

                -- vertical acceleration
                IF y_reading > DEAD_ZONE THEN

                    next_accel_y := MAX_ACCEL;

                ELSIF y_reading < -DEAD_ZONE THEN

                    next_accel_y := -MAX_ACCEL;

                ELSE

                    next_accel_y := 0;

                END IF;

                -- update velocity
                next_vel_x := vel_x + next_accel_x;
                next_vel_y := vel_y + next_accel_y;

                -- limit horizontal velocity
                IF next_vel_x > MAX_VEL THEN

                    next_vel_x := MAX_VEL;

                ELSIF next_vel_x < -MAX_VEL THEN

                    next_vel_x := -MAX_VEL;

                END IF;

                -- limit vertical velocity
                IF next_vel_y > MAX_VEL THEN

                    next_vel_y := MAX_VEL;

                ELSIF next_vel_y < -MAX_VEL THEN

                    next_vel_y := -MAX_VEL;

                END IF;

                -- horizontal friction
                IF next_accel_x = 0 THEN

                    IF next_vel_x > 0 THEN

                        next_vel_x := next_vel_x - 1;

                    ELSIF next_vel_x < 0 THEN

                        next_vel_x := next_vel_x + 1;

                    END IF;

                END IF;

                -- vertical friction
                IF next_accel_y = 0 THEN

                    IF next_vel_y > 0 THEN

                        next_vel_y := next_vel_y - 1;

                    ELSIF next_vel_y < 0 THEN

                        next_vel_y := next_vel_y + 1;

                    END IF;

                END IF;

                vel_x <= next_vel_x;
                vel_y <= next_vel_y;

                remaining_x <= next_vel_x;
                remaining_y <= next_vel_y;

                state <= move_x;

           -- horizontal movement -------------------------------------

            ELSIF state = move_x THEN

                IF remaining_x = 0 THEN

                    state <= move_y;

                ELSIF blocked THEN

                    -- stop horizontal movement
                    vel_x <= 0;
                    remaining_x <= 0;

                    state <= move_y;

                ELSE

                    pos_x <= candidate_x;

                    IF remaining_x > 0 THEN

                        remaining_x <= remaining_x - 1;

                    ELSE

                        remaining_x <= remaining_x + 1;

                    END IF;

                END IF;

            -- vertical movement------------------------------

            ELSIF state = move_y THEN

                IF remaining_y = 0 THEN

                    state <= idle;

                ELSIF blocked THEN

                    -- stop vertical movement
                    vel_y <= 0;
                    remaining_y <= 0;

                    state <= idle;

                ELSE

                    pos_y <= candidate_y;

                    IF remaining_y > 0 THEN

                        remaining_y <= remaining_y - 1;

                    ELSE

                        remaining_y <= remaining_y + 1;

                    END IF;

                END IF;

            END IF;

        END IF;

    END PROCESS;

    --output ball positon -------------------

    ball_x <= STD_LOGIC_VECTOR(TO_UNSIGNED(pos_x, 11));
    ball_y <= STD_LOGIC_VECTOR(TO_UNSIGNED(pos_y, 11));

END Behavioral;
