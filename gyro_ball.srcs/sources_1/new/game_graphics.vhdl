LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.NUMERIC_STD.ALL;

ENTITY game_graphics IS
    PORT (
        pixel_col : IN STD_LOGIC_VECTOR (10 DOWNTO 0);
        pixel_row : IN STD_LOGIC_VECTOR (10 DOWNTO 0);
        ball_x    : IN STD_LOGIC_VECTOR (10 DOWNTO 0);
        ball_y    : IN STD_LOGIC_VECTOR (10 DOWNTO 0);
        maze_flat : IN STD_LOGIC_VECTOR (575 DOWNTO 0);
        maze_done : IN STD_LOGIC;
        red_out   : OUT STD_LOGIC_VECTOR (3 DOWNTO 0);
        green_out : OUT STD_LOGIC_VECTOR (3 DOWNTO 0);
        blue_out  : OUT STD_LOGIC_VECTOR (3 DOWNTO 0)
    );
END game_graphics;

ARCHITECTURE Behavioral OF game_graphics IS
    COMPONENT game_map IS
        PORT (
            pixel_col  : IN STD_LOGIC_VECTOR (10 DOWNTO 0);
            pixel_row  : IN STD_LOGIC_VECTOR (10 DOWNTO 0);
            maze_flat  : IN STD_LOGIC_VECTOR (575 DOWNTO 0);
            maze_done  : IN STD_LOGIC;
            wall_pixel : OUT STD_LOGIC
        );
    END COMPONENT;
    CONSTANT BALL_RADIUS : INTEGER := 8;
    SIGNAL wall_pixel : STD_LOGIC;

BEGIN
    u_game_map : game_map
        PORT MAP (
            pixel_col  => pixel_col,
            pixel_row  => pixel_row,
            maze_flat  => maze_flat,
            maze_done  => maze_done,
            wall_pixel => wall_pixel
        );
    graphics_pr : PROCESS (pixel_col, pixel_row, ball_x, ball_y, wall_pixel)
        VARIABLE x_pos : INTEGER;
        VARIABLE y_pos : INTEGER;
        VARIABLE ball_center_x : INTEGER;
        VARIABLE ball_center_y : INTEGER;
        VARIABLE distance_x : INTEGER;
        VARIABLE distance_y : INTEGER;
    BEGIN
        x_pos := TO_INTEGER(UNSIGNED(pixel_col));
        y_pos := TO_INTEGER(UNSIGNED(pixel_row));
        ball_center_x := TO_INTEGER(UNSIGNED(ball_x));
        ball_center_y := TO_INTEGER(UNSIGNED(ball_y));
        distance_x := x_pos - ball_center_x;
        distance_y := y_pos - ball_center_y;
        IF (distance_x * distance_x + distance_y * distance_y) <= (BALL_RADIUS * BALL_RADIUS) THEN
            red_out <= "1111";
            green_out <= "0000";
            blue_out <= "0000";
        ELSIF wall_pixel = '1' THEN
            red_out <= "0011";
            green_out <= "0011";
            blue_out <= "0011";
        ELSE
            red_out <= "1111";
            green_out <= "1111";
            blue_out <= "1111";
        END IF;
    END PROCESS;
END Behavioral;