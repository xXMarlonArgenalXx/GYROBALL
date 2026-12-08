
library ieee;
use ieee.std_logic_1164.all;

entity top is
    port (
        -- Clock and reset
        clk_100mhz  : in std_logic;
        cpu_reset_n : in std_logic;

        -- Accelerometer
        acl_miso : in std_logic;
        acl_mosi : out std_logic;
        acl_sclk : out std_logic;
        acl_csn  : out std_logic;
        acl_int  : in std_logic_vector(1 downto 0);

        -- LEDs
        led : out std_logic_vector(15 downto 0);

        -- VGA outputs (NEW)
        vga_hsync : out std_logic;
        vga_vsync : out std_logic;
        vga_red   : out std_logic_vector(3 downto 0);
        vga_green : out std_logic_vector(3 downto 0);
        vga_blue  : out std_logic_vector(3 downto 0)
    );
end top;

architecture rtl of top is

    -- Clocking Wizard
    component clk_wiz_0 is
        port (
            clk_in1  : in std_logic;
            reset    : in std_logic;
            locked   : out std_logic;
            clk_out1 : out std_logic;
            clk_out2 : out std_logic
        );
    end component;

    -- Clock signals
    signal clk_5mhz  : std_logic;
    signal clk_40mhz : std_logic;
    signal locked    : std_logic;

    -- Reset signals
    signal rst_sync : std_logic_vector(1 downto 0)
        := (others => '1');

    signal rst_vga_sync : std_logic_vector(1 downto 0)
        := (others => '1');

    signal rst     : std_logic;
    signal rst_vga : std_logic;

    attribute ASYNC_REG : string;
    attribute ASYNC_REG of rst_sync : signal is "TRUE";
    attribute ASYNC_REG of rst_vga_sync : signal is "TRUE";

    -- Accelerometer signals
    signal acl_x, acl_y, acl_z :
        std_logic_vector(11 downto 0);

    signal acl_valid : std_logic;

    -- VGA signals (NEW)
    signal pixel_x : integer range 0 to 1055;
    signal pixel_y : integer range 0 to 627;

    signal video_on   : std_logic;
    signal frame_tick : std_logic;

    -- Ball position (NEW)
    signal ball_x : integer range 0 to 799;
    signal ball_y : integer range 0 to 599;

begin

    --------------------------------------------------
    -- 1. CLOCK GENERATION
    --------------------------------------------------

    u_clk_wiz : clk_wiz_0
        port map (
            clk_in1  => clk_100mhz,
            reset    => '0',
            locked   => locked,
            clk_out1 => clk_5mhz,
            clk_out2 => clk_40mhz
        );

    --------------------------------------------------
    -- 2. ACCELEROMETER RESET
    --------------------------------------------------

    process(clk_5mhz, locked, cpu_reset_n)
    begin
        if locked = '0' or cpu_reset_n = '0' then
            rst_sync <= (others => '1');

        elsif rising_edge(clk_5mhz) then
            rst_sync <= rst_sync(0) & '0';
        end if;
    end process;

    rst <= rst_sync(1);

    --------------------------------------------------
    -- 3. VGA RESET (NEW)
    --------------------------------------------------

    process(clk_40mhz, locked, cpu_reset_n)
    begin
        if locked = '0' or cpu_reset_n = '0' then
            rst_vga_sync <= (others => '1');

        elsif rising_edge(clk_40mhz) then
            rst_vga_sync <= rst_vga_sync(0) & '0';
        end if;
    end process;

    rst_vga <= rst_vga_sync(1);

    --------------------------------------------------
    -- 4. ACCELEROMETER CONTROLLER
    --------------------------------------------------

    u_acl : entity work.acl
        port map (
            clk       => clk_5mhz,
            rst       => rst,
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

    -- Preserve accelerometer LED debugging
    led <= acl_x(11 downto 4) &
           acl_y(11 downto 4);

    --------------------------------------------------
    -- 5. VGA SYNCHRONIZATION (NEW)
    --------------------------------------------------

    u_vga_sync : entity work.vga_sync
        port map (
            clk        => clk_40mhz,
            rst        => rst_vga,
            hsync      => vga_hsync,
            vsync      => vga_vsync,
            video_on   => video_on,
            frame_tick => frame_tick,
            pixel_x    => pixel_x,
            pixel_y    => pixel_y
        );

    --------------------------------------------------
    -- 6. TEMPORARY BALL POSITION (NEW)
    --------------------------------------------------

    ball_x <= 400;
    ball_y <= 300;

    --------------------------------------------------
    -- 7. GRAPHICS RENDERER (NEW)
    --------------------------------------------------

    u_renderer : entity work.renderer
        port map (
            pixel_x   => pixel_x,
            pixel_y   => pixel_y,
            ball_x    => ball_x,
            ball_y    => ball_y,
            video_on  => video_on,
            vga_red   => vga_red,
            vga_green => vga_green,
            vga_blue  => vga_blue
        );

end rtl;
