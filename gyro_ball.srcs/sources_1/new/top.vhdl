library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity top is
  port (
    clk_100mhz  : in std_logic;
    cpu_reset_n : in std_logic;
    acl_miso    : in std_logic;
    acl_mosi    : out std_logic;
    acl_sclk    : out std_logic;
    acl_csn     : out std_logic;
    acl_int     : in std_logic_vector(1 downto 0);
    led         : out std_logic_vector(15 downto 0);
    vga_red     : out std_logic_vector(3 downto 0);
    vga_green   : out std_logic_vector(3 downto 0);
    vga_blue    : out std_logic_vector(3 downto 0);
    vga_hsync   : out std_logic;
    vga_vsync   : out std_logic
  );
end top;

architecture rtl of top is

  -- clk_wiz_0

  component clk_wiz_0 is
    port (
      clk_in1  : in std_logic;
      reset    : in std_logic;
      locked   : out std_logic;
      clk_out1 : out std_logic;
      clk_out2 : out std_logic
    );
  end component;

  -- accelerometer

  component acl is
    generic (
      power_up_cycles : positive := 50_000;
      reset_cycles    : positive := 5_000;
      sample_cycles   : positive := 50_000
    );
    port (
      clk       : in std_logic;
      rst       : in std_logic;
      acl_miso  : in std_logic;
      acl_mosi  : out std_logic;
      acl_sclk  : out std_logic;
      acl_csn   : out std_logic;
      acl_int   : in std_logic_vector(1 downto 0);
      acl_x     : out std_logic_vector(11 downto 0);
      acl_y     : out std_logic_vector(11 downto 0);
      acl_z     : out std_logic_vector(11 downto 0);
      acl_valid : out std_logic
    );
  end component;

  --ball controller

  component ball_controller is
    port (
      pixel_clk : in std_logic;
      reset     : in std_logic;
      acl_valid : in std_logic;
      acl_x     : in std_logic_vector(11 downto 0);
      acl_y     : in std_logic_vector(11 downto 0);
      maze_flat : in std_logic_vector(575 downto 0);
      maze_done : in std_logic;
      ball_x    : out std_logic_vector(10 downto 0);
      ball_y    : out std_logic_vector(10 downto 0)
    );
  end component;

 -- game graphics

  component game_graphics is
    port (
      pixel_col : in std_logic_vector(10 downto 0);
      pixel_row : in std_logic_vector(10 downto 0);
      ball_x    : in std_logic_vector(10 downto 0);
      ball_y    : in std_logic_vector(10 downto 0);
      maze_flat : in std_logic_vector(575 downto 0);
      maze_done : in std_logic;
      red_out   : out std_logic_vector(3 downto 0);
      green_out : out std_logic_vector(3 downto 0);
      blue_out  : out std_logic_vector(3 downto 0)
    );
  end component;

  -- maze gen

  component maze_gen is
    port (
      clk       : in std_logic;
      reset_n   : in std_logic;
      start     : in std_logic;
      done      : out std_logic;
      maze_flat : out std_logic_vector(575 downto 0)
    );
  end component;

  --vga sync

  component vga_sync is
    port (
      pixel_clk : in std_logic;
      red_in    : in std_logic_vector(3 downto 0);
      green_in  : in std_logic_vector(3 downto 0);
      blue_in   : in std_logic_vector(3 downto 0);
      red_out   : out std_logic_vector(3 downto 0);
      green_out : out std_logic_vector(3 downto 0);
      blue_out  : out std_logic_vector(3 downto 0);
      hsync     : out std_logic;
      vsync     : out std_logic;
      pixel_row : out std_logic_vector(10 downto 0);
      pixel_col : out std_logic_vector(10 downto 0)
    );
  end component;

  --clk AND reset signals

  signal clk_5mhz  : std_logic;
  signal pixel_clk : std_logic;
  signal locked    : std_logic;

  signal rst_5_sync : std_logic_vector(1 downto 0)
      := (others => '1');

  signal rst_pix_sync : std_logic_vector(1 downto 0)
      := (others => '1');

  signal rst_5     : std_logic;
  signal rst_pixel : std_logic;

  signal clk_reset : std_logic;

  --accelerometer signals---------------------------------------------

  signal acl_x : std_logic_vector(11 downto 0);
  signal acl_y : std_logic_vector(11 downto 0);
  signal acl_z : std_logic_vector(11 downto 0);

  signal acl_valid : std_logic;

  signal acl_x_hold : std_logic_vector(11 downto 0)
      := (others => '0');

  signal acl_y_hold : std_logic_vector(11 downto 0)
      := (others => '0');

  signal acl_toggle : std_logic := '0';

  signal toggle_sync : std_logic_vector(1 downto 0)
      := (others => '0');

  signal seen_toggle : std_logic := '0';

  signal game_acl_x : std_logic_vector(11 downto 0);
  signal game_acl_y : std_logic_vector(11 downto 0);

  signal game_acl_valid : std_logic := '0';

  --ball position signals --------------------------------------

  signal ball_x : std_logic_vector(10 downto 0);
  signal ball_y : std_logic_vector(10 downto 0);

  --maze signals -----------------------------------------------

  signal maze_flat : std_logic_vector(575 downto 0);

  signal maze_done    : std_logic;
  signal maze_reset_n : std_logic;

  --automatic level generation ---------------------------------

  signal maze_start : std_logic := '1';

  signal previous_ball_x : integer range 0 to 2047
      := 70;

  -- Bottom-right maze exit
  constant EXIT_X     : integer := 760;
  constant EXIT_Y_MIN : integer := 520;
  constant EXIT_Y_MAX : integer := 563;

  --vga signals -----------------------------------------

  signal pixel_row : std_logic_vector(10 downto 0);
  signal pixel_col : std_logic_vector(10 downto 0);

  signal red_in   : std_logic_vector(3 downto 0);
  signal green_in : std_logic_vector(3 downto 0);
  signal blue_in  : std_logic_vector(3 downto 0);

begin

  -- i. clk gen -----------------------------------------------

  clk_reset <= not cpu_reset_n;

  u_clk_wiz : clk_wiz_0
    port map (
      clk_in1  => clk_100mhz,
      reset    => clk_reset,
      locked   => locked,
      clk_out1 => pixel_clk,
      clk_out2 => clk_5mhz
    );

  -- ii. accelerometer reset

  process(clk_5mhz, locked, cpu_reset_n)
  begin

    if locked = '0' or cpu_reset_n = '0' then

      rst_5_sync <= (others => '1');

    elsif rising_edge(clk_5mhz) then

      rst_5_sync <= rst_5_sync(0) & '0';

    end if;

  end process;

  rst_5 <= rst_5_sync(1);

  -- iii. vga & game reset

  process(pixel_clk, locked, cpu_reset_n)
  begin

    if locked = '0' or cpu_reset_n = '0' then

      rst_pix_sync <= (others => '1');

    elsif rising_edge(pixel_clk) then

      rst_pix_sync <= rst_pix_sync(0) & '0';

    end if;

  end process;

  rst_pixel <= rst_pix_sync(1);

  -- iv. automatic level generation --------------------------

  maze_reset_n <= not rst_pixel;

  process(pixel_clk)
  begin

    if rising_edge(pixel_clk) then

      if rst_pixel = '1' then

        maze_start <= '1';
        previous_ball_x <= 70;

      else

        -- store previous horizontal position
        previous_ball_x <= to_integer(unsigned(ball_x));

        -- wait for maze generator to acknowledge
        -- the request for a new maze
        if maze_start = '0' then

          if maze_done = '0' then

            maze_start <= '1';

          end if;

        elsif maze_done = '1' then

          -- detect crossing through the exit
          -- from inside the maze

          if previous_ball_x < EXIT_X and
             to_integer(unsigned(ball_x)) >= EXIT_X and
             to_integer(unsigned(ball_y)) >= EXIT_Y_MIN and
             to_integer(unsigned(ball_y)) <= EXIT_Y_MAX then

            -- request next randomly generated level
            maze_start <= '0';

          end if;

        end if;

      end if;

    end if;

  end process;

  --v. maze generator

  u_maze_gen : maze_gen
    port map (
      clk       => pixel_clk,
      reset_n   => maze_reset_n,
      start     => maze_start,
      done      => maze_done,
      maze_flat => maze_flat
    );

  -- vi. accelerometer controller

  u_acl : acl
    port map (
      clk       => clk_5mhz,
      rst       => rst_5,
      acl_miso  => acl_miso,
      acl_mosi  => acl_mosi,
      acl_sclk  => acl_sclk,
      acl_csn   => acl_csn,
      acl_int   => acl_int,
      acl_x     => acl_x,
      acl_y     => acl_y,
      acl_z     => acl_z,
      acl_valid => acl_valid
    );

  --vii. store accelerometer readings

  process(clk_5mhz)
  begin

    if rising_edge(clk_5mhz) then

      if rst_5 = '1' then

        acl_x_hold <= (others => '0');
        acl_y_hold <= (others => '0');
        acl_toggle <= '0';

      elsif acl_valid = '1' then

        acl_x_hold <= acl_x;
        acl_y_hold <= acl_y;
        acl_toggle <= not acl_toggle;

      end if;

    end if;

  end process;

  --viii. clock domain crossings

  process(pixel_clk)
  begin

    if rising_edge(pixel_clk) then

      if rst_pixel = '1' then

        toggle_sync <= (others => '0');
        seen_toggle <= '0';

        game_acl_x <= (others => '0');
        game_acl_y <= (others => '0');

        game_acl_valid <= '0';

      else

        toggle_sync <= toggle_sync(0) & acl_toggle;

        game_acl_valid <= '0';

        if toggle_sync(1) /= seen_toggle then

          seen_toggle <= toggle_sync(1);

          game_acl_x <= acl_x_hold;
          game_acl_y <= acl_y_hold;

          game_acl_valid <= '1';

        end if;

      end if;

    end if;

  end process;

  --ix. ball control

  u_ball_controller : ball_controller
    port map (
      pixel_clk => pixel_clk,
      reset     => rst_pixel,
      acl_valid => game_acl_valid,
      acl_x     => game_acl_x,
      acl_y     => game_acl_y,
      maze_flat => maze_flat,
      maze_done => maze_done,
      ball_x    => ball_x,
      ball_y    => ball_y
    );

  --x. game graphics

  u_game_graphics : game_graphics
    port map (
      pixel_col => pixel_col,
      pixel_row => pixel_row,
      ball_x    => ball_x,
      ball_y    => ball_y,
      maze_flat => maze_flat,
      maze_done => maze_done,
      red_out   => red_in,
      green_out => green_in,
      blue_out  => blue_in
    );

  -- xi. vga out

  u_vga_sync : vga_sync
    port map (
      pixel_clk => pixel_clk,
      red_in    => red_in,
      green_in  => green_in,
      blue_in   => blue_in,
      red_out   => vga_red,
      green_out => vga_green,
      blue_out  => vga_blue,
      hsync     => vga_hsync,
      vsync     => vga_vsync,
      pixel_row => pixel_row,
      pixel_col => pixel_col
    );

  --xii. accelerometer led debug

  led <= acl_x(11 downto 4) &
         acl_y(11 downto 4);

end rtl;