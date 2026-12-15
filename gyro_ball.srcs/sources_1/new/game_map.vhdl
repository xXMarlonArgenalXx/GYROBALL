
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity game_map is
  port (
    pixel_col  : in std_logic_vector(10 downto 0);
    pixel_row  : in std_logic_vector(10 downto 0);
    maze_flat  : in std_logic_vector(575 downto 0);
    maze_done  : in std_logic;
    wall_pixel : out std_logic
  );
end game_map;

architecture Behavioral of game_map is

  constant MAZE_X : integer := 40;
  constant MAZE_Y : integer := 36;
  constant CELL_WIDTH : integer := 60;
  constant CELL_HEIGHT : integer := 44;
  constant WALL_THICKNESS : integer := 8;
  constant MAZE_COLS : integer := 12;
  constant MAZE_ROWS : integer := 12;

begin

  maze_display : process(pixel_col, pixel_row, maze_flat, maze_done)
    variable x_pos : integer;
    variable y_pos : integer;
    variable cell_x : integer;
    variable cell_y : integer;
    variable local_x : integer;
    variable local_y : integer;
    variable cell_index : integer;
    variable north_wall : std_logic;
    variable south_wall : std_logic;
    variable east_wall : std_logic;
    variable west_wall : std_logic;
    variable wall_found : std_logic;
  begin

    x_pos := to_integer(unsigned(pixel_col));
    y_pos := to_integer(unsigned(pixel_row));
    wall_found := '0';

    if maze_done = '1' then
      if (
        x_pos >= MAZE_X and
        x_pos < MAZE_X + (MAZE_COLS * CELL_WIDTH) and
        y_pos >= MAZE_Y and
        y_pos < MAZE_Y + (MAZE_ROWS * CELL_HEIGHT)
      ) then

        cell_x := (x_pos - MAZE_X) / CELL_WIDTH;
        cell_y := (y_pos - MAZE_Y) / CELL_HEIGHT;
        local_x := (x_pos - MAZE_X) mod CELL_WIDTH;
        local_y := (y_pos - MAZE_Y) mod CELL_HEIGHT;
        cell_index := (cell_y * MAZE_COLS) + cell_x;

        north_wall := maze_flat((cell_index * 4) + 0);
        south_wall := maze_flat((cell_index * 4) + 1);
        east_wall  := maze_flat((cell_index * 4) + 2);
        west_wall  := maze_flat((cell_index * 4) + 3);

        -- Draw north walls for all cells.
        if north_wall = '0' and local_y < WALL_THICKNESS then
          wall_found := '1';
        end if;

        -- Draw west walls, leaving the entrance open at cell (0,0).
        if west_wall = '0' and local_x < WALL_THICKNESS then
          if not (cell_x = 0 and cell_y = 0) then
            wall_found := '1';
          end if;
        end if;

        -- Draw the outside bottom boundary.
        if cell_y = MAZE_ROWS - 1 then
          if south_wall = '0' and local_y >= CELL_HEIGHT - WALL_THICKNESS then
            wall_found := '1';
          end if;
        end if;

        -- Draw the outside right boundary, leaving the exit open at (11,11).
        if cell_x = MAZE_COLS - 1 then
          if east_wall = '0' and local_x >= CELL_WIDTH - WALL_THICKNESS then
            if not (cell_x = 11 and cell_y = 11) then
              wall_found := '1';
            end if;
          end if;
        end if;

      end if;
    end if;

    wall_pixel <= wall_found;

  end process;